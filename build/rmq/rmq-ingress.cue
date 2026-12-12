package rmq

import (
  t "env.pkg/types"

  s "env.config/spec"
  "env.config/kube"

  "encoding/yaml"
)

#spec: s.#spec

build: addon: rmq: {

  // _patch: [string]: {...}

  let px = #ingressPatch & {input: #spec.infra.rmq}
  let patch = px.out

  for pn,p in patch {
    
    let fileName = "\(pn)-patch.yml"
    step: (pn): t.step.#write & { 
      destination: t.dir.#infra & { path: fileName }
      content: yaml.Marshal(p.patch)
    }
  }
}


#ingressPatch: {

  r="input": #spec.infra.rmq
  out: kube.#ingressPatch

  #exposed: amqp: kube.#exposedService & {
    service: {name: r.name, namespace: r.namespace}
    port: r.amqp.port
  }

  if r.mqtt.enabled {
    #exposed: mqtt: kube.#exposedService & {
      service: {name: r.name, namespace: r.namespace}
      port: r.mqtt.port
    }
  }

  if r.webMqtt.enabled {
    #exposed: webMqtt: kube.#exposedService & {
      service: {name: r.name, namespace: r.namespace}
      port: r.webMqtt.port
    }
  }

  out: kube.#ingressPatch & { 
    #context: [for _,e in #exposed {e}] 
  }  
  
}