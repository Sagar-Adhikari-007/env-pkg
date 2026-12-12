package seq

import (
  t "env.pkg/types"

  s "env.config/spec"
  u "env.config/utils"

  "encoding/yaml"
)

#spec: s.#spec


build: addon: seq: {
  
  let #s = #spec.infra.seq
  let #im = #spec.infra.seq.image
  let tx = u.image.#transform & { input: {
    registry: [*#im.registry | "", *#spec.env.registry.hostname | ""]
    repository: *#s.image.repository | *""
    name: #im.name
    version: #im.version
  }}

  step: values: t.step.#write & { 
    destination: t.dir.#infra & {path: "values.yml"} 
    content: yaml.Marshal(_values)
  }

  _values: {
    image: {
      repository: tx.out.repository 
      tag:        tx.out.tag 
      pullPolicy: #spec.env.registry.pullPolicy
    }

    acceptEULA: "Y"

    // listenURI: "http://localhost:80,http://localhost:5341"
    ui: {
      containerPort: #s.ui.port
      service: port: #s.ui.port
    }
    ingestion: {
      containerPort: #s.port
      // ingress:
      //   enabled: true
      //   path: /
      //   hosts:
      //     - seq-dev-ingest.local
      service: port: #s.port
    }
    service: type: "ClusterIP"

    //# external ingest ingress
    // ingress:
    //   className: nginx
    //   annotations:
    //     nginx.ingress.kubernetes.io/proxy-buffering: "on"
    //     nginx.ingress.kubernetes.io/proxy-buffer-size: "128k"
    //     nginx.ingress.kubernetes.io/proxy-buffers-number: "4"
    resources: {
      limits: memory: #s.resources.limits.memory
    }

    // imagePullSecrets: []
    //# Enable persistence using Persistent Volume Claims
    //# ref: http://kubernetes.io/docs/user-guide/persistent-volumes/
    persistence: {
      enabled: #s.persistence.enabled

      //# The path the volume will be mounted at
      path: "/data"

      //# The subdirectory of the volume to mount to, useful in dev environments and one PV for multiple services.
      subPath: ""

      //# A manually managed Persistent Volume and Claim
      //# Requires persistence.enabled: true
      //# If defined, PVC must be created manually before volume will be bound
      // existingClaim:
      //# Seq data Persistent Volume Storage Class
      //# If defined, storageClassName: <storageClass>
      //# If set to "-", storageClassName: "", which disables dynamic provisioning
      //# If undefined (the default) or set to null, no storageClassName spec is
      //#   set, choosing the default provisioner.  (gp2 on AWS, standard on
      //#   GKE, AWS & OpenStack)
      //#
      // storageClass: "-" default: microk8s-hostpath
      accessMode: "ReadWriteOnce"
      size:       #s.persistence.storage //"500Mi"
    }

    // Additional environment variables to set on the Seq container
    // These can be used to set Seq configuration values that aren't
    // exposed directly through the chart
    // - name: MY_ENV_VAR
    //   value: "Some Value"
    extraEnvs: []

  }
}
