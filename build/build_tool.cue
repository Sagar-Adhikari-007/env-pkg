package bld


import (
  t "env.pkg/types"  

  "tool/exec"
  "tool/cli"

  "path"
  "list"
  "strings"

  "encoding/yaml"
)

_arg: {
  envType: string | *"" @tag(env)
  infra: string | *"" @tag(infra) 
}

_path: {
  infra: path.Join([path.Clean(_arg.infra), "infra"])
}

AO=addon: [string]: step: [string]: t.#step

command: build: {

  state: AO

  steps: [for aon,ao in state for _,s in ao.step {
    name: aon
    step: s
    pmap: infra: path.Join([_path.infra, aon, _arg.envType])
  }]
  
  tasks: STP = {

    "0": task: cli.Print & { text: "addons" }

    for ix,s in steps {

      let sn = "\(ix+1)"

      let tx = t.#task & {input: {step: s.step, pmap: s.pmap}}
      (sn): tx.out & {        
        task: $dep: STP["\(ix)"].task.$done
      }
    }
  }
}

command: debug: {
  let values = ["1", "2"]  
  let output = {
    a: yaml.Marshal(values)
    b: strings.Join(values, ",")
    c: list.Concat([values, ["3"]])
  }
  dbug: cli.Print & {text: output.a + output.b}
  generate: exec.Run & { cmd: values, stdout: string }
}