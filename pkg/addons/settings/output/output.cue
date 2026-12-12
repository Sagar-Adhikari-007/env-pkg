// package output

import (
  s "env.config/spec"
  "env.app/tx"
  a "env.config/spec/app"
  "env.config/kube"
)


#input: {
  
  sync: {
    app: a.#app
    svc: a.#service
    spec: s.#spec
  }
  cms: [string]: #cm
  cms: kvs: #cm
  cms: rbac: #cm 

  pkg: kvs: [string]: string
}

#cm: {
  name: string
  namespace: string
  config: {
    key: string
    label: [string]: string    
  }
  content: string
}

I=input: #input

out: {

  for k,v in I.cms {
    (k): {
      name: v.name
      namespace: v.namespace
      
      let meta = kube.#meta & {
        name: v.name
        namespace: v.namespace
        labels: v.config.label
      } 

      cm: kube.#configMap & {
        #context: meta
        data: (v.config.key): """
        \(v.content)
        """
      }  
    }
  }
}

out: pkg: kvs: [for k,v in I.pkg.kvs {key: k, value: v}]

out: "sync": {
  
  let cx = tx.#context & {input: I.sync}
  let ctx = cx.out

  name: ctx.name
  namespace: ctx.namespace

  deploy: {

    let m = kube.#meta & {
      name: ctx.name
      namespace: ctx.namespace
    }

    _ports: [for _,p in ctx.port {p}]
    _pn: string | *_ports[0].name | "error"
    // #v: bool & true && list.MinItems(_ports, 1)

    // policies
    let policies = kube.#clusterAccess &{
      #context: ctx
      #policies: [{ 
        apiGroups: [""]
        resources: ["configmaps", "secrets", "namespaces"]
        verbs: ["list", "watch", "create"]
      }]
    }

    policies
    let #serviceAccount = policies.account.metadata.name

    // deployment
    
    deployment: kube.#deployment & {
      #context: ctx  
      spec: template: spec: serviceAccount: #serviceAccount
      spec: template: spec: containers: [{
        readinessProbe: kube.probe.#httpReady & { httpGet: port: _pn }
        envFrom: [{configMapRef: {name: "pkg-config"}}]
      }]
    }

    // service
    service: kube.#service & { #context: m, #ports: _ports }

    // ingress
    ingress: kube.#ingress & { #context: {
      m
      ui: false
      api: { path: ctx.api.path, port: ctx.api.port } 
    }}
  }
}