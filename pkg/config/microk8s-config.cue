package config

import (
  s "env.config/spec"
  e "env.config/spec/env"
  t "env.pkg/types"
  
  "list"

  "encoding/yaml"
)

S=#spec: s.#spec

pkg: {
  
  config: _step: [string]: t.#step

  let mk8s = {

    version: "0.1.0"

    if S.env.registry != _|_ {
      #registryConfig & {
        #host: S.env.registry.hostname
        #scheme: S.env.registry.scheme
      }
    }

    #addonConfig & { #input: {
      spec: #spec
      addons: [] // // addons are enabled manually on install
      // addons: [for _,a in C.addon.config {a}]
    }}

    #kubeConfig
  }

  config: _step: microk8s: t.step.#write & {
    destination: t.dir.#pkg & {path: "microk8s-config.yaml"}
    content: yaml.Marshal(mk8s)
  }
}


#registryConfig: {

  #host: string
  #scheme: string

  containerdRegistryConfigs: {    
    let #h = "\(#scheme)://\(#host)"
    "\(#host)": """

      [host."\(#h)"]
      capabilities = ["pull", "resolve"]
      """
  }
}

#addonConfig: M={
  #input: {
    spec: s.#spec
    addons: [...t.addon.#spec]
  }

  addons: [...e.#addon]
  addonRepositories: [...e.#repository]

  _addon: [string]: e.#addon
  _addon: [N=string]: name: string | *N
  _repo: [string]: e.#repository  

  let i = M.#input
  let p = i.spec.env.pkg  

  // - core
  _addon: dns: {}
  _addon: rbac: {}
  _addon: metrics: name: "metrics-server"
  _addon: ingress: {}
  _addon: storage: name: i.spec.env.config.storage | "hostpath-storage"

  for cn,c in *p.addons.core.addons | [] {
    _addon: "\(cn)": c
  }

  for pao in i.addons {
    _addon: "\(pao.name)": {
      name: pao.name
      if p.arguments != _|_ { args: pao.arguments }
    }
  }

  for n,v in p.addons {
    if n == "core" {
      for a in v.addons { _addon: "\(a.name)": a }
    }    
    if n != "core" {
      _repo: "\(n)": v.repository
    }
  }  

  _repo: ext: e.#repository & {
    name: string | *"ext"
    url: string | *"/home/\(p.user.name)/\(i.spec.env.name)"
  }

  addons: [for _,c in M._addon {c}]
  addonRepositories: [for _,r in M._repo {r}]

  _addons: [for a in M._addons {a.name}]
  #v: true & list.UniqueItems(_addons)
}

#kubeConfig: {
  extraKubeAPIServerArgs: "--authorization-mode": "RBAC,Node"
    
  extraKubeletArgs: {
    "--cluster-dns": "10.152.183.10"
    "--cluster-domain": "cluster.local"
  }  
}