package types

import (
  "env.config/kube"

  // "strings"
  "encoding/yaml"
)

#command: {
  enable: string 
  disable?: string
}

cmd: {

  #lock: #command & {
    #file: string
    enable: """
    touch "${SNAP_DATA}/var/lock/\(#file)"
    """
        disable: """
    run_with_sudo "$SNAP/bin/rm" -f "$SNAP_DATA/var/lock/\(#file)"
    """    
  }

  #namespace: #command & {
    #ns: string
    enable: "\(#constant.kubectl) create ns \(#ns)"
    disable: "\(#constant.kubectl) delete ns \(#ns)"
  }

  #apply: #command & {
    #file: string
    enable: """
    \(#constant.kubectl) apply -f "\(#constant.cwd)/\(#file)"
    """    
        disable: """
    \(#constant.kubectl) delete -f "\(#constant.cwd)/\(#file)"
    """    
  }

  #patch: P = #command & {
    #input: {
      namespace: string
      resource: {name: string, type: string}
      file: string
    }
    let i = P.#input
    enable: """
    \(#constant.kubectl) -n \(i.namespace) patch \(i.resource.type)/\(i.resource.name) --patch-file "\(#constant.cwd)/\(i.file)"
    """    
  }

  wait: {

    #selector: S={
      resource: string

      label?: string
      name?: string
      
      _o: string 
      if S.label != _|_ {
        _o: "\(S.resource) -l \(S.label)"
      }
      if S.name != _|_ {
        _o: "\(S.resource)/\(S.name)"
      }
      // #v: true & !(if S.name == _|_  && S.label == _|_)
      #out: _o
    }
    
    // #selectorType: {label: string} | {name: string}

    #condition: W = #command & {
      #input: {
        namespace: string
        selector: #selector
        condition: {
          key: *"type" | "reason"
          value: string
        }
        timeout: string | *"180s"
      }
      let i = W.#input
      enable: """
      \(#constant.kubectl) -n \(i.namespace) wait --for='jsonpath={.status.conditions[?(@.\(i.condition.key)=="\(i.condition.value)")].status}=True' --timeout=\(i.timeout) \(i.selector.#out)
      """
    }

    #resourceType: R={
      type: string
      name: string
      #display: "\(R.type)/\(R.name)"
    }

    #created: W = #command & {
      #input: {
        namespace: string
        selector: *string | #resourceType
        condition: string | *#"--for='jsonpath={.metadata.creationTimestamp}'"#
        timeout: string | *"180s"
      }
      let i = W.#input
      #sel: string
      if (i.selector & string) != _|_ {
        #sel: "-l \(i.selector)"
      }
      if (i.selector & {...}) != _|_ {
        #sel: "\(*i.selector.resource | "")/\(*i.selector.name | "")"
      }
      enable: "\(#constant.kubectl) wait pods -n \(i.namespace) \(#sel) --for \(i.condition) --timeout=\(i.timeout)"
    }

    #rollout: W = #command & {
      #input: {
        namespace: string
        resource: {type: string | *"deploy", name: string}        
        timeout: string | *"180s"
      }
      let i = W.#input
      enable: "\(#constant.kubectl) -n \(i.namespace) rollout status \(i.resource.type)/\(i.resource.name) --timeout=\(i.timeout)"
    }
  }  
}

cmd: patch: #ingress: {
  i="input": kube.#ingressPatch 
  out: {
    commands: [string]: #command
    steps: [string]: #step
  }
  for pn,p in i {
    
    let fileName = "\(pn)-patch.yml"
    out: commands: (pn): cmd.#patch & { #input: {
      namespace: p.namespace
      resource: {name: p.name, type: p.type}
      file: fileName
    }}

    out: steps: (pn): step.#write & { 
      destination: dir.#addon & { path: fileName }
      content: yaml.Marshal(p.patch)
    }
  } 
}


// #selector: 
#labelSelector: string


// #constant: setDir: #"CURRENT_DIR=$(cd $(dirname "${BASH_SOURCE[0]}") && pwd)"#
#constant: setDir: #"""
CURRENT_DIR=$(cd $(dirname "${BASH_SOURCE[0]}") && pwd)
echo "cwd: $CURRENT_DIR"
"""#
#constant: binBash: "#!/bin/bash"
#constant: newLine: "\n"
#constant: enable:  "$SNAP/microk8s-enable.wrapper"
#constant: kubectl: "$SNAP/microk8s-kubectl.wrapper"
#constant: cwd: "${CURRENT_DIR}"
