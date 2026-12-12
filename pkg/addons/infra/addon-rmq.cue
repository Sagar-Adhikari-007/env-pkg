package infra

import (
  i "env.pkg/build/rmq"
  t "env.pkg/types"
  s "env.config/spec"
  "list"
)

S=#spec: s.#spec

_rmq: {
  name:          S.infra.rmq.name
  namespace:     S.infra.rmq.namespace
  // Operator removed — hostpath-storage still needed for PV
  prerequisites: ["dns", "ingress", "hostpath-storage"]
}

pkg: addon: rmq: A={

  _cmd:  [string]: t.#command
  _step: [string]: t.#step

  steps: list.Concat([
    [t.step.#mkdir & {folder: t.dir.#addon}],
    [for _, s in A._step {s}],
  ])

  let ao = t.#addon & {
    name:          _rmq.name
    prerequisites: _rmq.prerequisites
    commands: [for _, c in A._cmd {c}]
  }

  _step: "enable":  t.step.#enable  & {#ao: ao}
  _step: "disable": t.step.#disable & {#ao: ao}

  // Namespace applied first via deploy.yml — no separate namespace command
  // needed because Namespace is the first resource in the marshalled stream.

  // ── deploy.yml: contains Namespace, Secret, PV, PVC, ConfigMap,
  //               Deployment, Service, Ingress — all from rmq-deploy.cue
  _step: build: t.step.#kzBuild & {
    destination: t.dir.#addon & {path: "deploy.yml"}
  }
  _cmd: dep: t.cmd.#apply & {#file: "deploy.yml"}

  // Wait for the Deployment rollout (replaces the old RabbitmqCluster
  // condition wait which checked AllReplicasReady on the operator CRD)
  _cmd: depWait: t.cmd.wait.#rollout & {#input: {
    namespace: _rmq.namespace
    resource: {
      name: _rmq.name
      type: "statefulset"
    }
  }}

  // ── Ingress patches (AMQP, MQTT, WebMQTT TCP exposure) ───────────────────
  let px = i.#ingressPatch & {input: S.infra.rmq}
  let patch = px.out

  for pn, p in patch {
    let fileName = "\(pn)-patch.yml"
    _cmd: (pn): t.cmd.#patch & {#input: {
      namespace: p.namespace
      resource: {name: p.name, type: p.type}
      file: fileName
    }}
    _step: (pn): t.step.#copy & {
      source:      t.dir.#infra & {path: fileName}
      destination: t.dir.#addon & {path: fileName}
    }
  }

  // REMOVED:
  // _step: op (copy operator.yml)
  // _cmd:  op (apply operator.yml)
  // _cmd:  opWait (wait for rabbitmq-cluster-operator rollout)
  // _cmd:  depWait via condition/RabbitMqCluster/AllReplicasReady
  // _cmd:  ns (separate namespace apply — now inside deploy.yml stream)
}
