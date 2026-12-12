package infra

import (
  i "env.pkg/build/mssql"
  t "env.pkg/types"

  s "env.config/spec"  
  "list"
)

S=#spec: s.#spec

_mssql: {
  name: S.infra.mssql.name
  namespace: S.infra.mssql.namespace
  file: "deploy.yml"
} 

pkg: addon: mssql: M = { 

  name: _mssql.name

  steps: list.Concat([
    [t.step.#mkdir & {folder: t.dir.#addon}],
    [for _,s in M._step {s}]
  ])
  
  
  let ao = t.#addon & {
    name: _mssql.name
    prerequisites: ["dns", "ingress", "hostpath-storage"]
    commands: [for _,c in M._cmd {c}]
  }

  _step: "enable": t.step.#enable & {#ao: ao}
  _step: "disable": t.step.#disable & {#ao: ao}
  
  // namespace

  _cmd: ns: t.cmd.#namespace & {#ns: _mssql.namespace}

  // deployment

  _step: build: t.step.#kzBuild & {
    args: ["--enable-helm"]
    destination: t.dir.#addon & {path: _mssql.file}
  }

  _cmd: apply: t.cmd.#apply & {#file: _mssql.file}
  _cmd: wait: t.cmd.wait.#condition & { #input: {
    namespace: _mssql.namespace
    selector: {resource: "pod", label: "app.kubernetes.io/name=\(_mssql.name)"}
    condition: value: "ContainersReady"
    timeout: "600s"
  }}

  // ingress patch
  let px = i.#ingressPatch & { input: S.infra.mssql }
  let patch = px.out

  for pn,p in patch {
    let fileName = "\(pn)-patch.yml"
    _cmd: (pn): t.cmd.#patch & { #input: {
      namespace: p.namespace
      resource: {name: p.name, type: p.type}
      file: fileName
    }}
    _step: (pn): t.step.#copy & {
      source: t.dir.#infra & { path: fileName }
      destination: t.dir.#addon & { path: fileName }
    }
  }
}
