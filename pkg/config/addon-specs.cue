package config

import (
  t "env.pkg/types"

  s "env.config/spec"
)

#spec: s.#spec

pkg: config: #addon: [string]: t.addon.#spec

pkg: config: #addon: etcd: t.addon.#spec & {

  let e = #spec.infra.etcd

  name: e.name
  description: "Etcd deployment"
  version: "\(e.image.version)"  
  checkStatus: "statefulset.apps/\(e.name)"
}

pkg: config: #addon: rmq: t.addon.#spec & {

  let r = #spec.infra.rmq

  name: r.name
  description: "RabbitMQ Cluster Operator"
  version: r.image.version  
  checkStatus: "statefulset.apps/rmq-server"
}

pkg: config: #addon: mssql: t.addon.#spec & {

  let sq = #spec.infra.mssql

  name: sq.name
  description: "SQL Server Express"
  version: sq.image.version  
  checkStatus: "deployment.apps/\(sq.name)"
}

pkg: config: #addon: seq: t.addon.#spec & {

  let q = #spec.infra.seq

  name: q.name
  description: "Seq deployment"
  version: q.image.version  
  checkStatus: "deployment.apps/\(q.name)"
}

pkg: config: #addon: env: t.addon.#spec & {

  name: "env"
  description: "Environment config"
  version: "1.0"
  checkStatus: "${SNAP_DATA}/var/lock/env-enabled"
}

pkg: config: #addon: settings: t.addon.#spec & {

  let st = #spec.resource.settings

  name: st.name
  description: "Config Store - \(st.name)"
  version: "1.0"  
  checkStatus: "deployment.apps/config-sync"
}

for an,a in #spec.app {

  pkg: config: #addon: (an): {

    let svcs = [for _,svc in a.service {svc}]
    let last = svcs[len(svcs)-1]

    name: a.appId
    description: "Application \(a.appId)"
    version: "1.0"
    checkStatus: "deployment.apps/\(last.appId)-\(last.svcId)" 
  }
}
