package app

import (
  r "env.config/spec/resource"
  t "env.pkg/types"
  "env.config/kube"
  
  "list"
  "path"
)

settings: string
ARTS=artifacts: [...r.#artifact]
PK=pkg: config: [string]: string

app: [string]: {
  name: string
  namespace: string
  out: string    
}

app: [string]: service: [string]: {
  name: string
  namespace: string
  out: string    
}

#build: {
  cmd: [string]: t.#command  
  step: [string]: t.#step  
  ...
}


for an,av in app  {
  pkg: addon: (an): A = {
    
    name: av.name

    _app: #build & {wait: [string]: t.#wait}
    _svc: #build

    let ao = t.#addon & {

      name: av.name      
      prerequisites: ["env", settings]

      commands: list.Concat([    
        [for _,ac in A._app.cmd {ac}],
        [for _,aw in A._app.wait {aw}],
        [for _,sc in A._svc.cmd {sc}],
        [for _,sw in A._svc.wait {sw}]
      ]) 
    }

    steps: list.Concat([
      [
        t.step.#mkdir & {folder: t.dir.#addon},
        t.step.#enable & {#ao: ao}, 
        t.step.#disable & {#ao: ao}
      ],
      [for _,as in A._app.step {as}],
      [for _,ss in A._svc.step {ss}] 
    ])

    // artifacts
    for art in ARTS {      
      let cfgFile = path.Base(art.path)
      _app: step: (art.name): t.step.#copy & {        
        source: t.dir.#pkg & {path: art.path}
        destination: t.dir.#addon & {path: cfgFile}
      }
      _app: cmd: (art.name): t.#command & {
        let ex = t.cm.#fromFile & {#input: {name: art.name, namespace: av.namespace, filename: cfgFile}}
        enable: ex.out
        let dx = t.cm.#delete & {#input: {name: art.name, namespace: av.namespace}}
        disable: dx.out
      }
    }

    // app deploy

    let appFile = av.name + ".yml"

    _app: cmd: ns: t.cmd.#namespace & {#ns: av.namespace}
    let px = #pkgCx & {input: {name: "pkg-config", namespace: av.namespace, defaults: PK.config}}  
    _app: cmd: pkgcfg: px.out
    _app: cmd: apply: t.cmd.#apply & {#file: appFile}

    _app: step: (an): t.step.#write & { 
      destination: t.dir.#addon & { path: appFile }
      content: av.out 
    }    

    for sn,sv in av.service {

      let svcFile = sv.name + ".yml"
      
      let wx = #svcWait & {input: sv.deploy.deployment}
      _svc: wait: (sn): t.cmd.wait.#condition & { #input: { wx.out }}
      
      _svc: step: (sn): t.step.#write & { 
        destination: t.dir.#addon & { path: svcFile }
        content: sv.out 
      }

      _svc: cmd: (sn): t.cmd.#apply & {#file: svcFile}
    }
  }
}

#nameRef: { id: string, name: string }
#svcRef: {app: #nameRef, svc: #nameRef}

#svcWait: {  
  i="input": kube.#deployment
  out: t.cmd.wait.#condition.#input   
  out: {
    let l = *i.spec.selector.matchLabels.app | ""
    namespace: i.metadata.namespace
    selector: {resource: "pod", label: "app=\(l)"}
    condition: value: "ContainersReady"
  }
}

#pkgCx: {

  i="input": {name: string, namespace: string, defaults: [string]: string}
  
  let vars = t.cm.#fromArgs & { #input: {
    name: i.name 
    namespace: i.namespace
    defaults: [for k,v in i.defaults {key: k, value: v}]
  }}
  out: t.#command & {
    enable: """
    \(t.args.read)
    \(vars.out)
    """
  }
}