package input

import (
  s "env.config/spec"
  a "env.config/spec/app"
  r "env.config/spec/resource"

  "env.config/types"
  u "env.config/utils"

  "strings"
  "list"
  "encoding/base64"
)

S=#spec: s.#spec
KI=#kvi: {...}

_settings: r.#settings & S.resource.settings

input: sync: {

  _etcd: S.infra.etcd

  AV=app: {
    appId: "config"
    namespace: S.infra.etcd.namespace
    imageRepository: "ardvarc-onboard/config"
  }

  svc: a.#service & {

    appId: AV.appId
    svcId: "sync"    
    
    if _settings.sync.image != _|_ {      
      image: _settings.sync.image
    }

    let conn = u.url.#connection & { input: {
      scheme: "http"
      domain: _etcd
      port: _etcd.clientPort
      if _settings.rbac.enabled {
        credentials: {user: "root", password: S.env.name}
      }
    }}
    
    EVS=_vars: [string]: string

    for ix,t in _settings.templates {
      _vars: "Config__Store__Templates__\(ix)__Parameter": t.parameter
      _vars: "Config__Store__Templates__\(ix)__Variable": t.variable
    }

    _vars: "Config__Store__ConnectionString": conn.out
    _vars: "StoreNamespace": _settings.namespace
    _vars: "ENABLE_AUTH": "\(_settings.rbac.enabled)"
    if _settings.rbac.enabled {
      _vars: "Rbac__Root__Password": S.env.name
    }
    envVars: [for k,v in EVS {name: k, value: v}]
  }  

  spec: S
}

input: pkg: kvs: *S.env.config.variables | {}

input: cms: kvs: {
  
  name: _settings.name
  namespace: _settings.namespace
  config: _settings.sync.settings

  _nodes: {
    let kvo = KI & types.#nodeType 
    let values = [for n in kvo.#nodes {
      _k: [...string]
      _k: n.k
      key: strings.Join(_k, "/")
      value: n.v      
    }]    
    vals: [for v in values {"/\(v.key)=\(v.value)"}]
  }

  content: strings.Join(_nodes.vals, "\n") 
}


input: cms: rbac: {

  name: _settings.name + "-rbac"
  namespace: _settings.namespace
  config: _settings.sync.rbac

  let users = [for u in _rbac.users let uroles = strings.Join(u.roles, ",") {
    "user=\(u.name):\(u.password):\(uroles)"
  }]

  let roles = [for r in _rbac.roles for p in r.permissions {
    "role=\(r.name):\(p.type):\(p.key)"
  }]

  content: """
  \(strings.Join(roles, "\n"))
  \(strings.Join(users, "\n"))
  """  
}

_rbac: {

  roles: [...r.type.setting.#role]
  roles: _settings.rbac.roles

  AU=appUser: [string]: r.type.setting.#user
  let appRole = [for r in _settings.rbac.roles if r.name == "app" {r}]
  if len(appRole) == 1 {
    for an,av in S.app for sn,sv in av.service {
      appUser: (sn): {
        name: sv.svcId
        password: base64.Encode(null, sv.svcId)
        roles: ["app"]
      }
    }
  }

  users: [...r.type.setting.#user]
  users: list.Concat([
    _settings.rbac.users, 
    [for _,u in AU {u}]
  ])
}
