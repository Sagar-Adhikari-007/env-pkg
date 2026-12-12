package etcd

import (
  t "env.pkg/types"
  
  "env.config/kube"
  "encoding/yaml"
)


build: addon: etcd: {

  _patch: [string]: string

  for pn,p in _patch {
    let fileName = "\(pn)-patch.yml"
    step: (pn): t.step.#write & { 
      destination: t.dir.#infra & { path: fileName }
      content: p
    }
  }
}


build: addon: etcd: {

  _initial: {
    conf: kube.#configMap
    values: {...}
  }
  _member: {
    conf: kube.#configMap
    values: {...}
  }
  _single: {
    conf: kube.#configMap
    values: {...}
  }  

  let ix = _etcd.#conf & { input: {
    path: "initial"
    conf: yaml.Marshal(_initial.conf)
    values: yaml.Marshal(_initial.values)
  }}
  let mx = _etcd.#conf & { input: {
    path: "member"
    conf: yaml.Marshal(_member.conf)
    values: yaml.Marshal(_member.values)
  }}
  let sx = _etcd.#conf & { input: {
    path: "single"
    conf: yaml.Marshal(_single.conf)
    values: yaml.Marshal(_single.values)
  }}

  step: ix.out & mx.out & sx.out
}

_etcd: #conf: {
  i="input": {path: string, conf: string, values: string}
  out: [string]: t.#step

  out: "\(i.path)Dir": t.step.#mkdir & {folder: t.dir.#infra & {path: i.path +"/"}}
  out: "\(i.path)Conf": t.step.#write & { 
    destination: t.dir.#infra & { path: i.path + "/config.yml" }
    content: i.conf
  }
  out: "\(i.path)Vals": t.step.#write & { 
    destination: t.dir.#infra & { path: i.path + "/values.yml" }
    content: i.values
  }
}
