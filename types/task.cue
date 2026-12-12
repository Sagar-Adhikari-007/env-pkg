package types

import (

  // "tool/cli"
  "tool/file"
  "tool/exec"

  "list"
)

#task: {

  i="input": {step: #step, pmap: #pmap }
  // out: {task: {...}}
  out: {

    let s = i.step

    if s.id == "write" {
      let dest = #pth & {input: {p: i.pmap, d: s.destination}}
      // task: cli.Print & {text: "write: i: \(s.destination.id) o: \(dest.out)"}
      task: file.Create & {           
        filename: dest.out
        contents: s.content  
      }
    }    

    if s.id == "copy" {
      let src = #pth & {input: {p: i.pmap, d: s.source}}
      let dest = #pth & {input: {p: i.pmap, d: s.destination}}
      
      // task: cli.Print & {text: "copy: (i: \(s.source.id) o: \(src.out)) (i: \(s.destination.id) o: \(dest.out))"}

      task: exec.Run & {
        cmd: ["cp", src.out, dest.out]
        if s.env != _|_ {
          env: s.env
        }
      }
    }

    if s.id == "mkdir" {
      let fold = #pth & {input: {p: i.pmap, d: s.folder}}
      task: file.MkdirAll & { 
        path: fold.out
      }
    }   

    if s.id == "kzBuild" {

      let f = #pth & {input: {p: i.pmap, d: s.dir}}
      let dest = #pth & {input: {p: i.pmap, d: s.destination}}
      let kz = #kzCmd & {input: {cmd: s.cmd, args: s.args}}

      task: exec.Run & {
        cmd: kz.out
        dir: f.out
        stdout: string
      }
      w: file.Create & { 
        $dep: task.$done
        filename: dest.out
        contents: task.stdout
      }
    }
  }
}


#kzCmd: {
  i="input": {cmd?: [...string], args: [...string]}
  let c = *i.cmd | ["kubectl", "kustomize"]
  out: list.Concat([c, i.args])
}

