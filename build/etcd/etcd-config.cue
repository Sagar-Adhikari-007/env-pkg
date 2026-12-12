package etcd

import (
  s "env.config/spec"
  "env.config/kube"

  "encoding/yaml"
)

#spec: s.#spec


build: addon: etcd: {

  let ed = #spec.infra.etcd

  let port = { server: ed.peerPort, client: ed.clientPort, metrics: ed.metrics.port }

  _cluster: {
    domain: "${HOSTNAME}.${SERVICE_NAME}.\(ed.namespace).svc" // headless
    token: ed.cluster.token  
  }

  let m = kube.#meta &{
    name: ed.name + "-config"
    namespace: ed.namespace
  }

  let singleConf = yaml.Marshal(_singleConf)

  _single: conf: kube.#configMap & {
    #context: m
    data: "etcd.conf": singleConf
  }

  _initial: conf: kube.#configMap & {
    #context: m
    data: "etcd-template.conf": yaml.Marshal(_initialConf)
  }

  _member: conf: kube.#configMap & {
    #context: m
    data: {
      "etcd-template.conf": yaml.Marshal(_memberConf)
      "offline.conf": singleConf
    }
  }

  
  _singleConf: _conf & {
    
    let hostname = ed.name + "-0"

    // Human-readable name for this member.
    name: hostname

    //# This must be set to "new" for initial cluster bootstrapping. To scale
    //# the cluster up, this should be changed to "existing" when the replica
    //# count is increased. If set incorrectly, etcd makes an attempt to
    //# start but fail safely.
    "initial-cluster-state": "new"

    // List of this member's client URLs to advertise to the public.
    // The URLs needed to be a comma-separated list.
    "advertise-client-urls": "http://\(hostname).\(ed.namespace).svc:\(port.client)"
    // "initial-cluster":       "etcd=http://0.0.0.0:\(#etcd.peerPort)"
    //# The initial cluster flag needs to be updated to match the number of
    //# replicas configured. When combined, these are a little hard to read.
    //# Here is what a single parameterized peer looks like:
    //#   etcd-0=$(URI_SCHEME)://etcd-0.$(SERVICE_NAME):2380    
    "initial-cluster": "\(hostname)=http://\(hostname).\(ed.namespace).svc:\(port.server)"

    "initial-advertise-peer-urls": "http://\(hostname).\(ed.namespace).svc:\(port.server)"
  }


  _initialConf: _conf & {

    // Human-readable name for this member.
    name: "${ETCD_NAME}"

    //# This must be set to "new" for initial cluster bootstrapping. To scale
    //# the cluster up, this should be changed to "existing" when the replica
    //# count is increased. If set incorrectly, etcd makes an attempt to
    //# start but fail safely.
    "initial-cluster-state": "new"

    // List of this member's client URLs to advertise to the public.
    // The URLs needed to be a comma-separated list.
    "advertise-client-urls": "${ETCD_INITIAL_ADVERTISE_PEER_URLS}" ///_cluster.advertiseUrls.client
    // "initial-cluster":       "etcd=http://0.0.0.0:\(#etcd.peerPort)"
    //# The initial cluster flag needs to be updated to match the number of
    //# replicas configured. When combined, these are a little hard to read.
    //# Here is what a single parameterized peer looks like:
    //#   etcd-0=$(URI_SCHEME)://etcd-0.$(SERVICE_NAME):2380    
    "initial-cluster": "${ETCD_NAME}=http://\(_cluster.domain):\(port.server)"

    "initial-advertise-peer-urls": "${ETCD_INITIAL_ADVERTISE_PEER_URLS}" //"http://\(_cluster.domain):\(_cluster.port.server)"
  }

  _memberConf: _conf & {

    // Human-readable name for this member.
    name: "${ETCD_NAME}" 

    //# This must be set to "new" for initial cluster bootstrapping. To scale
    //# the cluster up, this should be changed to "existing" when the replica
    //# count is increased. If set incorrectly, etcd makes an attempt to
    //# start but fail safely.
    "initial-cluster-state": "${ETCD_INITIAL_CLUSTER_STATE}"  // "existing"
    "data-dir": "/data/etcd"
    "wal-dir": "/data/wal"

    // List of this member's client URLs to advertise to the public.
    // The URLs needed to be a comma-separated list.
    "advertise-client-urls": "${ETCD_INITIAL_ADVERTISE_PEER_URLS}" //_cluster.advertiseUrls
    // "initial-cluster":       "etcd=http://0.0.0.0:\(#etcd.peerPort)"
    //# The initial cluster flag needs to be updated to match the number of
    //# replicas configured. When combined, these are a little hard to read.
    //# Here is what a single parameterized peer looks like:
    //#   etcd-0=$(URI_SCHEME)://etcd-0.$(SERVICE_NAME):2380    
    "initial-cluster": "${ETCD_INITIAL_CLUSTER}" //"\(_cluster.hostname)=http://\(_cluster.domain):\(_port.server)"

    "initial-advertise-peer-urls": "${ETCD_INITIAL_ADVERTISE_PEER_URLS}"  // "http://\(_cluster.domain):\(_port.server)"
  }

  _conf: ed.conf & {

    // Path to the data directory.
    "data-dir": string | *"/data/new.etcd"
    //# In this example we're consolidating the WAL into sharing space with
    //# the data directory. This is not ideal in production environments and
    //# should be placed in it's own volume.
    "wal-dir": string | *"/data/new.wal"

    // metrics configuration
    if ed.metrics.enabled {
      metrics: "basic"
      "listen-metrics-urls": "http://0.0.0.0:\(ed.metrics.port)"
    }

    // Raise alarms when backend size exceeds the given quota. 0 means use the
    // default quota.
    "quota-backend-bytes":         0 //8589934592
    
    "listen-peer-urls":            "http://0.0.0.0:\(port.server)"

    // List of comma separated URLs to listen on for client traffic.
    "listen-client-urls": "http://0.0.0.0:\(port.client)"


    // Initial cluster token for the etcd cluster during bootstrap.
    //# Token used for cluster initialization. The recommendation for this is
    //# to use a unique token for every cluster. This example parameterized
    //# to be unique to the namespace, but if you are deploying multiple etcd
    //# clusters in the same namespace, you should do something extra to
    //# ensure uniqueness amongst clusters.
    "initial-cluster-token": _cluster.token

    // auto-compaction-mode ("periodic" or "revision").  
    "auto-compaction-mode":  *"periodic" | "revision"

    // auto-compaction-retention defines Auto compaction retention length for etcd.
    "auto-compaction-retention": string | *"30m"

    // Number of committed transactions to trigger a snapshot to disk.
    "snapshot-count": 75000

    // Maximum number of operations permitted in a single transaction.
    // Typical default is 128; setting to 2048 to allow larger transactions.
    "max-txn-ops": 2048

    // Maximum request size in bytes that the server will accept.
    // Helps protect against excessively large client requests.
    // Default is 1.5MB; here set to 10MB (10485760 bytes).
    "max-request-bytes": 10485760
  }
}

