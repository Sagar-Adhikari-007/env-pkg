package rmq

import (
  t "env.pkg/types"
  s "env.config/spec"
  "env.config/kube"
  "encoding/yaml"
)

#spec: s.#spec

let r = #spec.infra.rmq

build: addon: rmq: R={
  _dep: [string]: {...}
  _ds: [for _, d in R._dep {d}]
  step: deploy: t.step.#write & {
    destination: t.dir.#infra & {path: "deploy.yml"}
    content: yaml.MarshalStream(_ds)
  }
}

// Ingress for management UI — kept here as it uses kube.#ingress helper
build: addon: rmq: _dep: management: kube.#ingress & {
  #context: {
    name:      r.name
    namespace: r.namespace
    ui:        true
    api: {
      path: "/" + r.name
      port: 15672
    }
  }
  metadata: annotations: {
    "nginx.ingress.kubernetes.io/use-regex": "false"
  }
}
