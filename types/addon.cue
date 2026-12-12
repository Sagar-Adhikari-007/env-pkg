package types

import (

  "strings"
  "list"
)



#addon: {
  name: string
  commands: [...#command]
  // steps: [...#step] 
  prerequisites: [...string]
  setDir: bool | *true

  #setDir: string | *#constant.newLine
  if setDir {
    #setDir: #constant.setDir + #constant.newLine
  }

   ...
}


addon: #spec: {
  name: string
  description: string  
  version: string
  checkStatus: string   
  supportedArchitectures?: [...string] 
  arguments?: [...string] 
}


addon: #enable: E={
  #e: #addon
  out: string  

  _setDir: E.#e.#setDir
  _cmds: [for c in E.#e.commands {c.enable}]
  
  let prereqs = #prerequisites & {#reqs: E.#e.prerequisites}  
  let commands = strings.Join(E._cmds, #constant.newLine)
  out: """
  \(#constant.binBash)  

  echo "Enabling \(E.#e.name)"

  \(prereqs.out)

  echo "deploying \(E.#e.name)"

  \(E._setDir)
  \(commands)

  echo "Enabled \(E.#e.name)"
  """
}

addon: #disable: {
  #d: #addon
  out: string 

  _setDir: #d.#setDir
  _cmds: [for c in #d.commands if c.disable != _|_ {c.disable}]

  let commands = strings.Join(list.Reverse(_cmds), #constant.newLine)
  out: """
  \(#constant.binBash)  

  echo "Disabling \(#d.name)"

  echo "removing \(#d.name) deployment"

  \(_setDir)
  \(commands)

  echo "Disabled \(#d.name)"
  """
}

#prerequisites: R={
  #reqs: [...string]
  // string
  out: string | *""  
  if len(R.#reqs) > 0 {
    let reqs = strings.Join(R.#reqs, ",")
    let message = "... enabling prerequisites - \(reqs)" 
    let enables = strings.Join([for r in R.#reqs {"  $SNAP/microk8s-enable.wrapper \(r)"}], #constant.newLine) 
    out: """
    do_prerequisites() {
      echo "\(message)"
    \(enables)
      ${SNAP}/microk8s-status.wrapper --wait-ready --timeout 180 >/dev/null  
    }

    do_prerequisites
    """
  }
}

