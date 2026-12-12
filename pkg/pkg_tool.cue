package pkg


import (
  t "env.pkg/types"

  "tool/cli"

  "strings"
  "path"
  "list"
)


_arg: {
  envType: string | *"" @tag(env)
  infra: string | *"" @tag(infra)
  src: string | *"" @tag(src)
  pkg: string | *"" @tag(pkg)
}

_path: {
  _src: path.Clean(_arg.src) 
  env: _src
  pkg: string
  if _arg.pkg != "" {
    pkg: path.Clean(_arg.pkg)
  }
  if _arg.pkg == "" {
    pkg: path.Join([_src, "pkg"])
  }  
  infra: path.Join([path.Clean(_arg.infra), "infra"])
}


AO="addon": [string]: {
  name: string
  steps: [...t.#step]
}

CG="config": {
  name: string
  steps: [...t.#step]
}


command: "package": {

  state: AO

  let cfg = [for s in CG.steps {
    name: "config"
    pmap: pkg: _path.pkg
    step: s
  }]

  let aos = [for aon,ao in state for s in ao.steps {

    name: string
    if ao.name != _|_ {
      name: ao.name
    }
    if ao.name == _|_ {
      name: aon
    }

    pmap: [string]: string 
    
    pmap: infra: path.Join([_path.infra, name, _arg.envType])
    pmap: addon: path.Join([_path.pkg, "addons", name])
    pmap: pkg: _path.pkg
    pmap: env: _path.env
    
    step: s
  }]

  steps: list.Concat([cfg, aos])

  tasks: STP = {

    "0": task: cli.Print & { text: "packaging" }
    
    for ix,s in steps {

      let sn = "\(ix+1)"

      let tx = t.#task & {input: {step: s.step, pmap: s.pmap}}
      (sn): tx.out & {        
        task: $dep: STP["\(ix)"].task.$done
      }
    }
  }
}


// command: "config": {

//   mp=_p: pkg: _path.pkg

//   tasks: STP = {    

//     "0": task: cli.Print & { text: "config" }
    
//     let stps = *CG.steps | []
//     for ix,s in stps {

//       let sn = "\(ix+1)"
//       (sn): {
//         let tx = t.#task & {input: {step: s, pmap: mp}}
//         tx.out & {
//           task: $dep: STP["\(ix)"].task.$done 
//         }
//       }
//     }
//   } 
// }


// command: addons: {

//   state: AO

//   steps: [for aon,ao in state for s in ao.steps {

//     name: string
//     if ao.name != _|_ {
//       name: ao.name
//     }
//     if ao.name == _|_ {
//       name: aon
//     }
//     _p: [string]: string 
    
//     _p: infra: path.Join([_path.infra, name, _arg.envType])
//     _p: addon: path.Join([_path.pkg, "addons", name])
//     _p: pkg: _path.pkg
//     _p: env: _path.env
    
//     step: s, pmap: _p
    
//   }]

//   tasks: STP = {

//     "0": task: cli.Print & { text: "addons" }

//     for ix,s in steps {

//       let sn = "\(ix+1)"

//       let tx = t.#task & {input: {step: s.step, pmap: s.pmap}}
//       (sn): tx.out & {        
//         task: $dep: STP["\(ix)"].task.$done
//       }
//     }
//   }
// }

command: debug: {

  let a = ["1", "2"]
  b: strings.Join(a, ", ")
  // dbug: cli.Print & {text: b}
  dbug: cli.Print & {text: b}

}