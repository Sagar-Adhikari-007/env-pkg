package mssql

import (
  t "env.pkg/types"

  s "env.config/spec"
  "env.config/kube"

  "encoding/yaml"
)

#spec: s.#spec

build: addon: mssql: {

  let sq = #spec.infra.mssql  

  #mssqlProbe: {kube.probe.#exec, ...} // kube.probe.#timings  

  _step: probe: t.step.#write & { 
    destination: t.dir.#infra & { path: "patch.yml" }
    content: yaml.Marshal(_probe)
  }

  let d = kube.spec.#deployment
  _probe: {
    apiVersion: d.apiVersion
    kind: d.kind
    metadata: name: sq.name
    spec: template: spec: containers: [{
      name: sq.name
      let qry = "select name from sys.databases"
      readinessProbe: #mssqlProbe & {
        exec: command: [
          "/opt/mssql-tools18/bin/sqlcmd", 
          "-S", "localhost", 
          "-U", sq.user.name, 
          "-P", sq.user.password,
//           """
// -P "\(sq.user.password)"
// """, 
          "-C", 
          """
          -Q "\(qry)"
          """
        ]
        
        initialDelaySeconds: 10
        periodSeconds: 10
      }
    }]
  }
}


