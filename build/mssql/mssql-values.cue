package mssql

import (
  t "env.pkg/types"
  s "env.config/spec"
  u "env.config/utils"

  "encoding/yaml"
)

#spec: s.#spec


build: addon: mssql: {

  let #m = #spec.infra.mssql
  let #im = #spec.infra.mssql.image
  let tx = u.image.#transform & { input: {
    registry: [*#im.registry | "", *#spec.env.registry.hostname | ""]
    repository: *#m.image.repository | ""
    name: #m.image.name
    version: #m.image.version
  }}

  step: values: t.step.#write & { 
    destination: t.dir.#infra & { path: "values.yml" }
    content: yaml.Marshal(_values)
  }

  _values: {
    replicas: 1
    image: {
      repository: tx.out.repository 
      pullPolicy: #spec.env.registry.pullPolicy 
      tag:        tx.out.tag 
    }
    ACCEPT_EULA: value: "y"
    MSSQL_PID: value: "Express"
    MSSQL_AGENT_ENABLED: value: "false"
    hostname:    #m.user.name 
    sa_password: #m.user.password 
    containers: ports: containerPort: #m.port
    podAnnotations: {}
    podSecurityContext: fsGroup: 10001
    service: {
      type: "ClusterIP"
      port: #m.port
    }
    pvc: {
      mssqldataaccessMode: "ReadWriteOnce"
      mssqldbsize:         #m.persistence.storage 
    }
  }
}