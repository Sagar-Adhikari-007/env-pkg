package etcd

import (
  s "env.config/spec"
  "env.config/kube"
  t "env.config/types"

  "encoding/yaml"
)


S=#spec: s.#spec  

build: addon: etcd: {

  _patch: [string]: string

  let px = #ingressPatch & { input: S.infra.etcd }
  for pn,p in px.out {
    _patch: (pn): yaml.Marshal(p.patch)
  }
}

#ingressPatch: {
  i="input": s.#spec.infra.etcd
  out: kube.#ingressPatch
  out: #context: [{
    service: {name: i.name, namespace: i.namespace}
    port: t.#portSpec & {
      name: "client"
      port: i.clientPort
    }
  }]
}
