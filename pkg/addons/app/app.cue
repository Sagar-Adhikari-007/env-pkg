package app

import (
  s "env.config/spec"
  a "env.app/app"
  sv "env.app/svc"

  "encoding/yaml"
)

// cue eval ./deploy/app.cue --with-context -l "#spec:" /c/dev/env/onboard/ws/test/pkg/env.yml -c -e out.ardvarc --out text

S=#spec: s.#spec
a
sv

pkg: config: *S.env.config.variables | {}
settings: string
settings: S.resource.settings.name
artifacts: [for _,cv in (*S.resource.artifact.config | {}) {cv}]

for an,av in S.app {
  app: (an): {
    name: string
    namespace: string
    AD=deploy: {...}
    // out: {
    //   deploy: yaml.MarshalStream([for n,d in AD if n != "pkg" {d}])
    //   pkg: *AD.pkg | {...}
    // }
    out: yaml.MarshalStream([for n,d in AD if n != "pkg" {d}])

    for sn,_ in av.service {
      service: (sn): {
        name: string
        SD=deploy: {...}
        out: yaml.MarshalStream([for _,d in SD {d}])
      }
    }
  }
}