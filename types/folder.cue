package types

import (
  "path"
)

#dir: {
  id: "infra" | "pkg" | "addon" | "scripts" | "env" // "ref" | "patch"
  path: string | *""
  ...
}


dir: #infra: #dir & {id: "infra", artifact: bool | *false}
// dir: #patch: #dir & {id: "patch"}
dir: #pkg: #dir & {id: "pkg"}
dir: #addon: #dir & {id: "addon"}
dir: #env: #dir & {id: "env"}
// dir: #scripts: #dir & {id: "scripts"}
// dir: #ref: #dir & {id: "ref"}


#pmap: [string]: string

#pth: {
  i="input": { d: #dir, p: #pmap }
  out: string
  let base = i.p[i.d.id]
  if i.d.path == "" {
    out: base
  }
  if i.d.path != "" {
    // prefix files in infra so they are (git) ignored - except artifacts
    let isArtifact =  *i.d.artifact | false
    let underscore = i.d.id == "infra" && !isArtifact
    if !underscore {
      out: path.Join([base, i.d.path])
    }
    if underscore {
      let p = path.Split(i.d.path)
      _f: [
        if p[0] == "" {"_" + i.d.path}, // is file only
        if p[1] == "" {i.d.path},       // is dir only
        {path.Join([p[0], "_" + p[1]])}
      ]
      out: path.Join([base, _f[0]])
    }
  }  
}