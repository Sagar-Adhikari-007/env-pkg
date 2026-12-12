package infra

import (
  s "env.config/spec"
  t "env.pkg/types"
)

S=#spec: s.#spec


_seq: {

  name: S.infra.seq.name
  namespace: S.infra.seq.namespace
  prerequisites: ["dns", "ingress", "hostpath-storage"]
  file: "deploy.yml"
}


pkg: addon: seq: {

  name: _seq.name

  let ao = t.#addon & {
    name: _seq.name 
    prerequisites: _seq.prerequisites

    commands: [
      t.cmd.#namespace & {#ns: _seq.namespace},
      t.cmd.#apply & {#file: _seq.file},
      t.cmd.wait.#condition & { #input: {
        namespace: _seq.namespace
        selector: {resource: "pod", label: "app=\(_seq.name)"}
        condition: value: "ContainersReady"
      }}
    ]
  }

  steps: [
    t.step.#mkdir & {folder: t.dir.#addon},
    t.step.#enable & {#ao: ao},
    t.step.#disable & {#ao: ao},
    t.step.#kzBuild & {
      args: ["--enable-helm"]
      destination: t.dir.#addon & {path: _seq.file}  
    }    
  ]
}

