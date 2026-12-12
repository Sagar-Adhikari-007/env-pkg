package infra

import (
  b "env.pkg/build/etcd"
  t "env.pkg/types"
  s "env.config/spec"  
)

S=#spec: s.#spec

_etcd: {

  name: S.infra.etcd.name
  namespace: S.infra.etcd.namespace
  memberFile: "member.yml" 
  initialFile: "initial.yml"
  singleFile: "single.yml" 

}

pkg: addon: etcd: { 

  _cmd: [string]: t.#command
  _step: [string]: t.#step

  ao: t.#addon & {
    name: _etcd.name
    prerequisites: ["dns", "hostpath-storage", "ingress"]

    commands: [for _,c in _cmd {c}]
  }

  _cmd: ns: t.cmd.#namespace & {#ns: _etcd.namespace}
  _cmd: args: _command.read
  _cmd: apply: _command.apply
  _cmd: wait: t.cmd.wait.#condition & { #input: {
    namespace: _etcd.namespace
    selector: {resource: "pod", label: "app.kubernetes.io/name=\(_etcd.name)"}
    condition: value: "ContainersReady"
  }}

  steps: [for _,s in _step {s}]

  _step: mkdir: t.step.#mkdir & {folder: t.dir.#addon}
  _step: enable: t.step.#enable & {#ao: ao}
  _step: disable: t.step.#disable & {#ao: ao}
}

pkg: addon: etcd: {  
    // patch
  let px = b.#ingressPatch & { input: S.infra.etcd }

  for pn,p in px.out {
    let fileName = "\(pn)-patch.yml"
    _cmd: (pn): t.cmd.#patch & { #input: {
      namespace: p.namespace
      resource: {name: p.name, type: p.type}
      file: fileName
    }}
    _step: (pn): t.step.#copy & {
      source: t.dir.#infra & { path: fileName }
      destination: t.dir.#addon & { path: fileName }
    }
  } 
}

pkg: addon: etcd: {   
  
  _step: member: t.step.#kzBuild & {
    args: ["--enable-helm"]
    dir: t.dir.#infra & {path: "member/"}
    destination: t.dir.#addon & { path: _etcd.memberFile }
  }
  _step: initial: t.step.#kzBuild & {
    args: ["--enable-helm"]
    dir: t.dir.#infra & {path: "initial/"}
    destination: t.dir.#addon & { path: _etcd.initialFile }
  }
  _step: single: t.step.#kzBuild & {
    args: ["--enable-helm"]
    dir: t.dir.#infra & {path: "single/"}
    destination: t.dir.#addon & { path: _etcd.singleFile }
  }
}



_command: {

  read: t.#command & {enable: t.args.read}

  // apply: t.#command & {
  apply: {

    _join: {     

      let eqx = t.args.#value & {input: {
        name: "EQUIPMENT_IDENTIFIER"
        default: _etcd.name
      }} 
      let deviceName = t.cm.#kvFromArg & {input: {
        name: "ETCD_NAME", 
        default: eqx.out
      }}

      let deviceUrl = t.cm.#kvFromArg & {input: {
        name: "DEVICE_URL"
        default: _config.advertiseUrls.peer
      }}

      let serverUrl = t.cm.#kvFromArg & {input: {
        name: "SERVER_URL"
        default: _config.advertiseUrls.client
      }}

      let cm = t.cm.#create & {#input: {        
        name: _config.cm.name
        namespace: _config.cm.namespace
        kvs: [deviceName.out, deviceUrl.out, serverUrl.out]
      }} 

      let member = t.cmd.#apply & {#file: _etcd.memberFile}
      command: """
        echo "\(deviceName.out.value) joining cluster"
        \(cm.out)
        \(member.enable)
      """
    }

    _init: {

      let initial = t.cmd.#apply & {#file: _etcd.initialFile}

      let serverName = t.cm.#kvFromArg & {input: {
        name: "ETCD_NAME", 
        default: _etcd.name
      }}
      
      let clusterUrl = t.cm.#kvFromArg & {input: {
        name: "CLUSTER_URL"
        default: _config.advertiseUrls.peer
      }}

      let cm = t.cm.#create & {#input: {        
        name: _config.cm.name
        namespace: _config.cm.namespace
        kvs: [serverName.out, clusterUrl.out]
      }} 

      command: """
        echo "creating initial cluster node - \(serverName.out.value)"
        \(cm.out)
        \(initial.enable)
      """
    }
    
    _single: {
      let single = t.cmd.#apply & {#file: _etcd.singleFile}
      command: """
        echo "creating single node"
        \(single.enable)
      """
    }

    let mx = t.args.#condition & { #input: { 
      ifs: [
        { arg: _config.arg.join, command: _join.command },
        { arg: _config.arg.init, command: _init.command }
      ]
      els: _single.command
    }}

    enable: mx.out
  }
}

// _member: {
//   args: [
//     "ETCD_NAME", 
//     "ETCD_INITIAL_CLUSTER", 
//     "ETCD_INITIAL_ADVERTISE_PEER_URLS",
//     "ETCD_INITIAL_CLUSTER_STATE",
//     "ETCD_ADVERTISE_CLIENT_URLS"
//     ]
// }


_config: {
  let ed = S.infra.etcd

  advertiseUrls: {
    let domain = "${HOSTNAME}.${SERVICE_NAME}.\(ed.namespace).svc" // headless  
    let urls = ed.cluster.advertiseUrls      
    client: *urls.client | "http://\(domain):\(ed.clientPort),http://${HOSTNAME}.\(ed.namespace).svc:\(ed.clientPort)" 
    peer: *urls.peer | "http://\(domain):\(ed.peerPort)"
  }

  // _name: ed.cluster
  cm: name:  "cluster-config"
  cm: namespace: ed.namespace
  
  arg: {
    init: "init"
    join: "join"
  }
}

