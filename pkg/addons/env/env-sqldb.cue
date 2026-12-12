package env

import (
  s "env.config/spec"
  t "env.pkg/types"
  p "path"
)

S = #spec: s.#spec

let dbs = *S.resource.sql | {}

for _, db in dbs {

  pkg: addon: env: {

    _cmd: [string]: t.#command
    _step: [string]: t.#step

    let sq = #spec.infra.mssql

    _cmd: (db.name): #podCommand & { #name: sq.name, #ns: sq.namespace }

    let restoreFile = p.Base(db.restore.file)
    _step: (sq.name): t.step.#copy & {
      source: t.dir.#env & { path: db.restore.file }
      destination: t.dir.#addon & { path: restoreFile }
      contentType: "binary"
    }

    // creds per db (optional in future)
    let tx = #dbRestore & { input: {
      database: db.database
      file: restoreFile
      namespace: sq.namespace
      creds: { name: sq.user.name, password: sq.user.password }
    }}

    _cmd: tx.out

    // --- NEW: Run SQL script if provided ---
    if db.script != _|_ && db.script.file != _|_ {
      let scriptFile = p.Base(db.script.file)

      // Step to copy the script into the addon dir
      _step: "\(sq.name)-script": t.step.#copy & {
        source: t.dir.#env & { path: db.script.file }
        destination: t.dir.#addon & { path: scriptFile }
        contentType: "text"
      }

      // Command to copy & execute inside MSSQL pod
      _cmd: "\(db.database)-script": t.#command & {
        enable: """
        \(t.#constant.kubectl) -n \(sq.namespace) cp "\(t.#constant.cwd)/\(scriptFile)" "$MSSQL_POD:/tmp/\(scriptFile)"
        \(t.#constant.kubectl) -n \(sq.namespace) exec -it "$MSSQL_POD" -- /opt/mssql-tools18/bin/sqlcmd -S localhost -U \(sq.user.name) -P "\(sq.user.password)" -C -i "/tmp/\(scriptFile)"
        """
      }
    }
  }

}

#podCommand: t.#command & {
  #name: string
  #ns: string

  enable: """
  MSSQL_POD=$("\(t.#constant.kubectl)" -n \(#ns) get pods -l app.kubernetes.io/name=\(#ns) -o jsonpath={.items[0].metadata.name})
  """
}

// Database restore command definitions
#dbRestore: {
  i = "input": {
    database: string
    file: string
    namespace: string
    creds: { name: string, password: string }
    remote: "/tmp"
  }
  out: [string]: t.#command
  let dest = "\(i.remote)/\(i.file)"
  out: "\(i.database)-cp": enable: """
  \(t.#constant.kubectl) -n \(i.namespace) cp "\(t.#constant.cwd)/\(i.file)" "$MSSQL_POD:\(dest)"
  """
  out: "\(i.database)-res": enable: """
  \(t.#constant.kubectl) -n \(i.namespace) exec -it "$MSSQL_POD" -- /opt/mssql-tools18/bin/sqlcmd -S localhost -U \(i.creds.name) -P "\(i.creds.password)" -C -Q "RESTORE DATABASE [\(i.database)] FROM DISK = '\(dest)' WITH RECOVERY"
  """
}
