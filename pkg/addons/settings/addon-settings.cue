package settings

import (
  t "env.pkg/types"  

  "list"
  "encoding/yaml"
)


#cm: {
  name: string
  namespace: string
  cm: {...}
  ...
}

#sync: {
  name: string
  namespace: string
  deploy: [string]: {...}
  ...
}

SY=sync: #sync
KV=kvs: #cm
RB=rbac: #cm
PK=pkg: kvs: [...t.cm.#kv]

pkg: addon: settings: { 

  cmd: [string]: t.#command
  step: [string]: t.#step  

  name: KV.name

  steps: list.Concat([
    [t.step.#mkdir & {folder: t.dir.#addon}],
    [for _,s in step {s}]
  ])  

  let ao = t.#addon & {
    name: KV.name
    prerequisites: ["etcd", "env"]
    commands: [for _,c in cmd {c}]
  }
  
  step: "enable": t.step.#enable & {#ao: ao}
  step: "disable": t.step.#disable & {#ao: ao}

  cmd: ns: t.cmd.#namespace & {#ns: KV.namespace}
  
  // pkg config
  let cm = t.cm.#fromArgs & {#input: {
    name: "pkg-config" 
    namespace: SY.namespace
    defaults: PK.kvs 
  }}
  cmd: pkg: t.#command & {
    enable: """
    \(t.args.read)
    \(cm.out)
    """    
  }

  // sync
  let syncFile = SY.name + ".yml"

  step: sync: t.step.#write & { 
    destination: t.dir.#addon & {path: syncFile} 
    content: yaml.MarshalStream([for _,d in SY.deploy {d}])
  }
  // _step: syncBuild: t.step.#kzBuild & {         
  //   destination: t.dir.#addon & {path: _sync.file}
  // }

  cmd: sync: t.cmd.#apply & {#file: syncFile}
  cmd: syncWait: t.cmd.wait.#condition & { #input: {
    namespace: SY.namespace
    selector: {resource: "pod", label: "app=\(SY.name)"}
    condition: value: "ContainersReady"
  }}

  // settings config

  let kvsFile = KV.name + ".yml"  
  cmd: kvs: t.cmd.#apply & {#file: kvsFile}
  step: kvs: t.step.#write & { 
    destination: t.dir.#addon & {path: kvsFile}
    content: yaml.Marshal(KV.cm)
  }   

  // rbac config

  let rbacFile = RB.name + ".yml"
  // _cmd: ns: t.cmd.#namespace & {#ns: RB.namespace}
  cmd: rbac: t.cmd.#apply & {#file: rbacFile}
  step: rbac: t.step.#write & { 
    destination: t.dir.#addon & {path: rbacFile}
    content: yaml.Marshal(RB.cm)
  }   
}

