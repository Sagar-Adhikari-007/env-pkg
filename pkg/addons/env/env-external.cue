package env

import (
  t "env.pkg/types"
  s "env.config/spec"

  sa "env.config/spec/app"
  se "env.config/spec/env"
  
  "env.config/types"
  "env.config/kube"

  "encoding/yaml"

)

S=#spec: s.#spec


if S.env.external != _|_ {

  pkg: addon: env: {

    _cmd: [string]: t.#command
    _step: [string]: t.#step
    _prereq: [string]: string


    _prereq: ext: "ingress"
    
    let tx = #externalPatch & {input: {app: S.app, external: S.env.external}}

    for en,ing in tx.out {

      for pn,pv in ing let name = "\(en)-\(pn)" {
        let fileName = name + "-patch.yml"
        _step: (name): t.step.#write & { 
          destination: t.dir.#addon & { path: fileName }
          content: yaml.Marshal(pv.patch)
        }        
        _cmd: (name): t.cmd.#patch & { #input: {
          namespace: pv.namespace
          resource: {name: pv.name, type: pv.type}
          file: fileName
        }}
      } 
    }    
  }
}

#externalPatch: {

  i="input": {app: sa.#spec.app, external: se.r.#external }
  out: [string]: kube.#ingressPatch

  _svc: [string]: {namespace: string}

  for an,av in i.app for sn,sv in av.service if sv.port.external != _|_ {

    let tx = #extName & {ext: sv.port.external}
    _svc: (tx.o): namespace: av.namespace      
  }

  for en,ps in i.external {

    let svc = _svc[en]

    let exps = [for pn,p in ps {        
      kube.#exposedService & {
        service: {name: en, namespace: svc.namespace}
        port: p & types.#portSpec
      }
    }]

    out: (en): kube.#ingressPatch & { #context: exps }
  }

  #extName: {
    i="ext": types.#externalPort
    o: string

    _keys: [for k,_ in i {k}]
    if len(_keys) == 1 {
      o: _keys[0]
    }
  }
}