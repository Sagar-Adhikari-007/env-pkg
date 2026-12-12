package types

import (
  "strings"
)

args: #ifelse: {
  i=#input: {arg: string, trueCommand: string, falseCommand: string}
  out: """
  if [[ -v args[\(i.arg)] ]]; then
  \(i.trueCommand)
  else
  \(i.falseCommand)
  fi
  """
}

args: #condition: {
  #if: {arg: string, command: string}
  i=#input: {ifs: [...#if], els?: string}
  out: string
  _o: [string]: cmd: string
  for ix,ic in i.ifs {
    _o: "\(ix)": {
      ct: string 
      if ix == 0 { ct: "if" }
      if ix > 0 { ct: "elif" }
      cmd: """
      \(ct) [[ -v args[\(ic.arg)] ]]; then
      \(ic.command)
      """
    }
  }
  _ifs: strings.Join([for _,c in _o {c.cmd}], "\n")
  _els: string | *""
  if i.els != _|_ {
    _els: """
    else
    \(i.els)
    """
  }  
  out: """
  \(_ifs)
  \(_els)
  fi
  """
}

// args: #if: {
//   i=#input: {arg: string, command: string}
//   out: """
//   if [[ -v args[\(i.arg)] ]]; then
//   \(i.command)
//   fi
//   """
// }

args: #ifnot: {
  i=#input: {arg: string, command: string}
  out: """
  if ! [[ -v args[\(i.arg)] ]]; then
  \(i.command)
  fi
  """
}

args: #value: {
  i=input: {name: string, default?: string}
  out: string
  if i.default == _|_ {
    out: "${args[\(i.name)]}" 
  }
  if i.default != _|_ {
    out: "${args[\(i.name)]:-\(i.default)}" 
  }
}

args: read: """

if ! [[ -z "$*" ]]; then
  echo "arguments: $*"
fi 

declare -A args
read -ra ARG_ARR <<<"$@"
for arg in "${ARG_ARR[@]}"; do
  read -r key value <<<$(echo "$arg" | gawk -F "=" '{print $1 ,$2}')
  args[$key]=$value
done
"""

args: #envsubst: {  
  #kv: {key: string, value: string}
  i=#input: {source: string, destination: string, vars: [...#kv] | []}
  _exports: string | *""
  if len(i.vars) > 0 {
    let exports = [for a in i.vars {"export \(a.key)=\(a.value)"}]
    _exports: string.Join(exports, "\n")
  }
  out: """
  \(_exports)

  envsubst < \(i.source) > \(i.destination)
  """
}

cm: #kv: {key: string, value: string}
cm: #kvFromArg: {  
  i=input: {name: string, default?: string}
  out: cm.#kv
  out: {
    let ax = args.#value & {input: i}
    key: i.name
    value: ax.out
  }
}

cm: #create: {  
  i=#input: {name: string, namespace: string, kvs: [...cm.#kv]}
  let pairs = [for kv in i.kvs {"--from-literal=\(kv.key)=\(kv.value)"}]  
  out: """
  \(#constant.kubectl) create configmap \(i.name) -n \(i.namespace) \(strings.Join(pairs, " "))
  """  
}

cm: #delete: {
  i=#input: {name: string, namespace: string}
  out: """
  \(#constant.kubectl) delete configmap \(i.name) -n \(i.namespace)
  """  
}

cm: #fromFile: {
  i=#input: {name: string, namespace: string, filename: string}
  out: """
  \(#constant.kubectl) create configmap \(i.name) -n \(i.namespace) --from-file=\(#constant.cwd)/\(i.filename)
  """
}

cm: #fromArgs: {
  i=#input: {name: string, namespace: string, defaults: [...cm.#kv] | *[]}
  _defaults: string
  if len(i.defaults) == 0 {
    _defaults: ""
  }
  if len(i.defaults) > 0 {
    let defs = #defaults & {input: i.defaults}
    _defaults: strings.Join(defs.out, "\n")
  }
  out: """
  \(_defaults)

  params=()
  for key in "${!args[@]}"; do
    params+=("--from-literal=$key=${args[$key]}")
  done

  \(#constant.kubectl) create configmap \(i.name) -n \(i.namespace) "${params[@]}"
  """  
  #defaults: {
    i="input": [...cm.#kv]
    let defs = [for d in i {#default & {input: d}}]
    out: [...string]
    out: [for d in defs {d.out}]
  }
  #default: {
    i="input": cm.#kv
      out: """
      if ! [[ -v args[\(i.key)] ]]; then
        args["\(i.key)"]="\(i.value)"
      fi
      """  
  }  
}