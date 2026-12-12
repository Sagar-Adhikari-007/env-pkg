package env

import (
  s "env.config/spec"
  t "env.pkg/types"

  "list"
)

_env: {
  name: "env" 
}

S=#spec: s.#spec

pkg: addon: env: E={

  _cmd: [string]: t.#command
  _step: [string]: t.#step
  
  name: _env.name
  steps: list.Concat([
    [t.step.#mkdir & {folder: t.dir.#addon}],
    [for _,s in _step {s}]
  ])

  _prereq: [string]: string

  let ao = t.#addon & {
    name: _env.name
    prerequisites: list.Concat([
      [for k,_ in S.infra {k}],
      [for _,v in E._prereq {v}]
    ])
      
    commands: list.Concat([
      [for _,c in E._cmd {c}],
      [t.cmd.#lock & {#file: "env-enabled"}]
    ])
  }
    
  _step: "enable": t.step.#enable & {#ao: ao}
  _step: "disable": t.step.#disable & {#ao: ao}

}