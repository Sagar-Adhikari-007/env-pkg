package config

import (

  t "env.pkg/types"
  "encoding/yaml"
)

pkg: config: CFG={

  name: "config"
  steps: [for _,s in CFG._step {s}]
}

pkg: C={

  config: _step: [string]: t.#step

  config: #addon: [string]: t.addon.#spec

  let specs = [for _,s in C.config.#addon { #addonDeclaration & {#spec: s} }]
  let aos = {
    "microk8s-addons": {
      description: "List of extended addons."
      addons: specs
    }
  }
  
  config: _step: addons: t.step.#write & {
    destination: t.dir.#pkg & {path: "addons.yaml"}
    content: yaml.Marshal(aos)
  }
}

#addonDeclaration: A={

  #spec: t.addon.#spec

  let d = A.#spec

  name: d.name
  description: d.description

  version: d.version 
  if d.checkStatus != _|_ {
    check_status: d.checkStatus
  }

  let archs = *d.supportedArchitectures | ["amd64"]
  supported_architectures: archs
}

