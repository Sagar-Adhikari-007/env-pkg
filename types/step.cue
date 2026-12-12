package types

#step: {
  id: "copy" | "write" | "writeYaml" | "kzBuild" | "transform" | "mkdir"
  ...
}


step: {

  #copy: #step & {
    id: "copy"
    source: #dir
    destination: #dir
    env?: [string]: string
    contentType: *"text" | "binary"
  }

  #write: #step & {
    id: "write"
    destination: #dir
    content: string
  }

  #kzBuild: #step & {
    id: "kzBuild"
    dir: #dir | *{id: "infra"}
    cmd?: [...string]
    args: [...string] | *[]
    destination: #dir
  }

  #transform: #step & {
    id: "transform"
    source: #dir
    destination: #dir
    replace: [...#replacement]
    contentType: "text"
  }

  #mkdir: #step & {
    id: "mkdir"
    folder: #dir    
  }

  #replacement: {key: string, value: string}

  #enable: #step & {
    #ao: #addon
    let enable = addon.#enable & {#e: #ao}  
    step.#write & {
      destination: dir.#addon & {path: "enable"} 
      content: enable.out
    }
  }

  #disable: #step & {
    #ao: #addon
    let disable = addon.#disable & {#d: #ao}  
    step.#write & {
      destination: dir.#addon & {path: "disable"} 
      content: disable.out
    }
  }


  // #read: #step & {
  //   id: "read"
  //   source: #dir
  //   content: string
  // }

  // #transform: #step & {
  //   id: "transform"
  //   source: #dir
  //   destination: #dir
  //   tx: [...#tx] 
  //   #tx: {
  //     input: string | *"input"
  //     out: string
  //   }
  // }

  // #kzCreate: #step & {
  //   id: "kzCreate"
  //   files: [...string] 
  //   destination: #dir
  // }
}
