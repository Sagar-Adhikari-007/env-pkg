package seq

import (

  t "env.pkg/types"

  s "env.config/spec"
  "env.config/kube"

  "encoding/yaml"
)

#spec: s.#spec


build: addon: seq: {

  let #s = #spec.infra.seq

  let ingress = kube.#ingress & { #context: {
    name: #s.name
    namespace: #s.namespace
    api: {port: 80, path: "/" + #s.name}
  }}

  step: ing: t.step.#write & { 
    destination: t.dir.#infra & {path: "ingress.yml"} 
    content: yaml.Marshal(ingress)
  }
}
