package etcd

import (
  s "env.config/spec"
  "env.config/kube"
  "env.config/types"
  u "env.config/utils"
)

S=#spec: s.#spec

build: addon: etcd: {

  _initial: values: _values & {    
    cluster: {
      enabled: true
      join: false
      setup: image: _image.setup
    }
  }

  _member: values: _values & {
    cluster: {
      enabled: true
      join: true
      setup: image: _image.setup
    }
  }

  _single: values: _values & {
    cluster: enabled: false
  }
  
  let e = S.infra.etcd    
  
  _values: {
    nameOverride: e.name
    fullnameOverride: e.name
  
    // Default values for etcd.
    // This is a YAML-formatted file.
    // Declare variables to be passed into your templates.
    replicaCount: 1
    image: _image.etcd
    podAnnotations: {}
    podLabels: {}
    
    metrics: {
      enabled: e.metrics.enabled
      port: e.metrics.port
    }

    port: {
      client: e.clientPort
      server: e.peerPort
    }
    config: etcd: {      
      name: string | *"etcd-config"
      path: string | *"/config"
      file: string | *"/config/etcd.conf"
    }

    resources: {
      // We usually recommend not to specify default resources and to leave this as a conscious
      // choice for the user. This also increases chances charts run on environments with little
      // resources, such as Minikube. If you do want to specify resources, uncomment the following
      // lines, adjust them as necessary, and remove the curly braces after 'resources:'.
      limits: {
        cpu:    "150m"
        memory: "512Mi"
      }
      requests: {
        cpu:    "100m"
        memory: "128Mi"
      }
    }

    readinessProbe: kube.probe.#httpReady &{
      httpGet: port: 8080

      initialDelaySeconds: 10
      periodSeconds:       5
      timeoutSeconds:      5
      successThreshold:    1
      failureThreshold:    30
    }
    livenessProbe: kube.probe.#httpLive &{
      httpGet: port: 8080

      initialDelaySeconds: 15
      periodSeconds:       10
      timeoutSeconds:      5
      failureThreshold:    3
    }

    data: {
      name:             "etcd-data"
      path:             "/data"
      storageClassName?: string // default storage class
      capacity:         e.persistence.storage
    }

    // Additional volumes on the output Deployment definition.
    volumes: []

    // Additional volumeMounts on the output Deployment definition.
    volumeMounts: []
    nodeSelector: {}
    tolerations: []
    affinity: {}
  }
}

_image: {

  #type: { repository: string, pullPolicy: string, tag: string }

  etcd: #type
  setup: #type
  
  let policy = S.env.registry.pullPolicy
  let e = S.infra.etcd
  let reg = *S.env.registry.hostname | ""

  let ex = #tx & {input: {image: e.image, registry: reg}}
  etcd: {repository: ex.out.repository, pullPolicy: policy, tag: ex.out.tag}

  let sx = #tx & {input: {image: e.cluster.setup.image, registry: reg}}
  setup: {repository: sx.out.repository, pullPolicy: policy, tag: sx.out.tag}

  #tx: {
    i=input: {image: types.#image, registry: string}
    let reg = [*i.image.registry | "", *i.registry | ""]
    let ix = u.image.#transform & { input: {
      registry: reg
      repository: *i.image.repository | ""
      name: i.image.name
      version: i.image.version
    }}
    out: ix.out
  }
}