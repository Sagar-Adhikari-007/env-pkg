package mssql

import (
  t "env.pkg/types"
  s "env.config/spec"
  "env.config/kube"

  "env.config/types"

  "encoding/yaml"
)

#spec: s.#spec


#ingressPatch: {
  sq="input": #spec.infra.mssql
  out: kube.#ingressPatch

  let exposed = kube.#exposedService & {
    service: {name: sq.name, namespace: sq.namespace}
    port: types.#portSpec & { name: sq.name, port: sq.port }
  }
  out: kube.#ingressPatch & { #context: [exposed] }
}


build: addon: mssql: {

  let sq = #spec.infra.mssql
  let px = #ingressPatch & { input: sq }
  let patch = px.out

  for pn,p in patch {
    
    let fileName = "\(pn)-patch.yml"
    step: (pn): t.step.#write & { 
      destination: t.dir.#infra & { path: fileName }
      content: yaml.Marshal(p.patch)
    }
  }

  // for pn,p in patch {
  //   let fileName = "\(pn)-patch.yml"

  //   cmd: (pn): t.cmd.#patch & { #input: {
  //     namespace: p.namespace
  //     resource: {name: p.name, type: p.type}
  //     file: fileName
  //   }}

  //   step: (pn): t.step.#write & { 
  //     destination: t.dir.#addon & { path: fileName }
  //     content: yaml.Marshal(p)
  //   }
  // }
}