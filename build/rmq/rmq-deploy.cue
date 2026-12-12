
package rmq

import (
    c "env.config/spec"
    "strings"
    "list"
)

#spec: c.#spec

build: addon: rmq: {
    let r = #spec.infra.rmq
    let fb = r.logForwarding

    // ── Namespace ──────────────────────────────────────────────
    _dep: namespace: {
        apiVersion: "v1"
        kind:       "Namespace"
        metadata: name: r.namespace
    }

    // ── Secret ─────────────────────────────────────────────────
    _dep: secret: {
        apiVersion: "v1"
        kind:       "Secret"
        metadata: {
            name:      "\(r.name)-default-user"
            namespace: r.namespace
        }
        type: "Opaque"
        stringData: {
            RABBITMQ_DEFAULT_USER: r.user.name
            RABBITMQ_DEFAULT_PASS: r.user.password
        }
    }

    // ── RabbitMQ ConfigMap ─────────────────────────────────────
    _dep: configmap: {
        apiVersion: "v1"
        kind:       "ConfigMap"
        metadata: {
            name:      "\(r.name)-config"
            namespace: r.namespace
        }
        data: {
            _base: {
                "management.path_prefix": "/\(r.name)"

                if r.mqtt.enabled {
                    "mqtt.listeners.tcp.default": "\(r.mqtt.port.port)"
                }

                if r.webMqtt.enabled {
                    "web_mqtt.tcp.port": "\(r.webMqtt.port.port)"
                }

                if r.logging.enabled {
                    "log.file.level":    r.logging.fileLevel
                    "log.console.level": r.logging.consoleLevel
                    "log.file":          r.logging.logPath
                    "log.file.rotation.size":  "\(r.logging.rotation.size)"
                    "log.file.rotation.count": "\(r.logging.rotation.count)"
                }

                if r.additionalConfig != _|_ {
                    r.additionalConfig
                }
            }

            let confLines = [for k, v in _base {
                "\(k) = \(v)"
            }]

            let confStr = strings.Join(confLines, "\n")
            "rabbitmq.conf": confStr

            _plugins: {
                _list: list.Concat([
                    ["rabbitmq_management", "rabbitmq_federation"],
                    if r.mqtt.enabled {
                        ["rabbitmq_mqtt"]
                    },
                    if r.webMqtt.enabled {
                        ["rabbitmq_web_mqtt"]
                    },
                ])
            }

            let pluginStr = strings.Join(_plugins._list, ",\n     ")
            "enabled_plugins": "[     \(pluginStr)]."
        }
    }

    // ── Fluent Bit ConfigMap ───────────────────────────────────
    if fb.enabled {
        let fluentBitLines = [
            "[SERVICE]",
            "    Flush                     1",
            "    Log_Level                 info",
            "    storage.path              \(fb.storage.mountPath)",
            "    storage.sync              normal",
            "    storage.checksum          off",
            "    storage.backlog.mem_limit \(fb.storage.backlogMemLimit)",
            "",
            "[INPUT]",
            "    Name              tail",
            "    Tag               rabbitmq",
            "    Path              \(r.logging.logPath)*",
            "    DB                \(fb.storage.mountPath)/rmq-tail.db",
            "    DB.Sync           normal",
            "    Read_from_Head    false",
            "    Refresh_Interval  1",
            "    Rotate_Wait       30",
            "    Skip_Long_Lines   On",
            "    storage.type      filesystem",
            "",
            "[FILTER]",
            "    Name   grep",
            "    Match  rabbitmq",
            "    Regex  log \(fb.filter.regex)",
            "",
            "[FILTER]",
            "    Name   modify",
            "    Match  rabbitmq",
            "    Add    Application RabbitMQ",
            "    Add    Namespace \(r.namespace)",
            "    Add    PodName \(r.name)-0",
            "    Add    LogSource rabbitmq.log",
            "    Rename log @m",
            "    Add    LogLevel Error",
            "",
            "[OUTPUT]",
            "    Name          http",
            "    Match         rabbitmq",
            "    Host          \(fb.seq.host)",
            "    Port          \(fb.seq.port)",
            "    URI           \(fb.seq.uri)",
            "    Format        json_lines",
            "    Json_date_key @t",
            "    Json_date_format iso8601",
            "    Header        Content-Type application/vnd.serilog.clef",
            "    Retry_Limit   False",
        ]

        let fluentBitConfigContent = strings.Join(fluentBitLines, "\n")

        _dep: fluentBitConfig: {
            apiVersion: "v1"
            kind:       "ConfigMap"
            metadata: {
                name:      "\(r.name)-fluent-bit-config"
                namespace: r.namespace
            }
            data: {
                "fluent-bit.conf": fluentBitConfigContent
            }
        }
    }

    // ── PersistentVolume: RabbitMQ logs ─────────────────────────
    if r.logging.enabled && r.logging.pv.enabled {
        _dep: pv: {
            apiVersion: "v1"
            kind:       "PersistentVolume"
            metadata: {
                name: "\(r.name)-logs-pv"
                labels: type: "local"
            }
            spec: {
                storageClassName: ""
                capacity: storage: r.logging.pv.storage
                accessModes: ["ReadWriteOnce"]
                claimRef: {
                    apiVersion: "v1"
                    kind:       "PersistentVolumeClaim"
                    name:       "\(r.name)-logs-pvc"
                    namespace:  r.namespace
                }
                hostPath: {
                    path: r.logging.pv.hostPath
                    type: r.logging.pv.hostPathType
                }
                persistentVolumeReclaimPolicy: "Retain"
                volumeMode: "Filesystem"
            }
        }
    }

    // ── PersistentVolumeClaim: RabbitMQ logs ────────────────────
    if r.logging.enabled && r.logging.pv.enabled {
        _dep: pvc: {
            apiVersion: "v1"
            kind:       "PersistentVolumeClaim"
            metadata: {
                name:      "\(r.name)-logs-pvc"
                namespace: r.namespace
            }
            spec: {
                storageClassName: ""
                accessModes: ["ReadWriteOnce"]
                volumeName: "\(r.name)-logs-pv"
                resources: requests: storage: r.logging.pv.storage
                volumeMode: "Filesystem"
            }
        }
    }

    // ── PersistentVolumeClaim: RabbitMQ data ────────────────────
    _dep: dataPvc: {
        apiVersion: "v1"
        kind:       "PersistentVolumeClaim"
        metadata: {
            name:      "\(r.name)-data-pvc"
            namespace: r.namespace
        }
        spec: {
            accessModes: ["ReadWriteOnce"]
            storageClassName: r.logging.pv.storageClassName
            resources: requests: storage: r.logging.pv.storage
            volumeMode: "Filesystem"
        }
    }

    // ── Service ─────────────────────────────────────────────────
    _dep: service: {
        apiVersion: "v1"
        kind:       "Service"
        metadata: {
            name:      r.name
            namespace: r.namespace
        }
        spec: {
            selector: app: r.name
            ports: list.Concat([
                [
                    {name: "amqp",       port: 5672,  targetPort: 5672},
                    {name: "management", port: 15672, targetPort: 15672},
                ],
                if r.mqtt.enabled {
                    [{
                        name: "mqtt"
                        port: r.mqtt.port.port
                        targetPort: r.mqtt.port.port
                    }]
                },
                if r.webMqtt.enabled {
                    [{
                        name: "web-mqtt"
                        port: r.webMqtt.port.port
                        targetPort: r.webMqtt.port.port
                    }]
                },
            ])
        }
    }

    // ── Headless Service ────────────────────────────────────────
    _dep: headlessService: {
        apiVersion: "v1"
        kind:       "Service"
        metadata: {
            name:      "\(r.name)-headless"
            namespace: r.namespace
        }
        spec: {
            clusterIP: "None"
            selector: app: r.name
            ports: [
                {name: "amqp",       port: 5672},
                {name: "management", port: 15672},
            ]
        }
    }

    // ── StatefulSet ─────────────────────────────────────────────
    _dep: statefulset: {
        apiVersion: "apps/v1"
        kind:       "StatefulSet"
        metadata: {
            name:      r.name
            namespace: r.namespace
        }
        spec: {
            replicas:    1
            serviceName: "\(r.name)-headless"
            selector: matchLabels: app: r.name

            template: {
                metadata: labels: app: r.name

                spec: {
                    terminationGracePeriodSeconds: 30

                    containers: list.Concat([
                        // ── RabbitMQ container ────────────────
                        [{
                            name:  "rabbitmq"
                            image: "\(r.image.name):\(r.image.version)"

                            ports: list.Concat([
                                [
                                    {containerPort: 5672},
                                    {containerPort: 15672},
                                ],
                                if r.mqtt.enabled {
                                    [{containerPort: r.mqtt.port.port}]
                                },
                                if r.webMqtt.enabled {
                                    [{containerPort: r.webMqtt.port.port}]
                                },
                            ])

                            envFrom: [{
                                secretRef: name: "\(r.name)-default-user"
                            }]

                            env: [
                                {
                                    name:  "RABBITMQ_CONFIG_FILE"
                                    value: "/etc/rabbitmq/rabbitmq"
                                },
                                {
                                    name:  "RABBITMQ_NODENAME"
                                    value: "rabbit@\(r.name)-0"
                                },
                            ]

                            startupProbe: {
                                tcpSocket: port: 5672
                                initialDelaySeconds: 20
                                periodSeconds:       5
                                failureThreshold:    24
                                timeoutSeconds:      5
                            }

                            readinessProbe: {
                                tcpSocket: port: 15672
                                periodSeconds:    10
                                failureThreshold: 3
                                timeoutSeconds:   10
                            }

                            livenessProbe: {
                                tcpSocket: port: 5672
                                initialDelaySeconds: 60
                                periodSeconds:       60
                                failureThreshold:    3
                                timeoutSeconds:      10
                            }

                            volumeMounts: list.Concat([
                                [
                                    {
                                        name:      "config"
                                        mountPath: "/etc/rabbitmq"
                                    },
                                    {
                                        name:      "data"
                                        mountPath: "/var/lib/rabbitmq/mnesia"
                                    },
                                ],
                                if r.logging.enabled && r.logging.pv.enabled {
                                    [{
                                        name:      "logs"
                                        mountPath: r.logging.mountPath
                                    }]
                                },
                            ])

                            resources: {
                                requests: {
                                    cpu:    "1000m"
                                    memory: "500Mi"
                                }
                                limits: {
                                    cpu:    r.resources.cpu
                                    memory: r.resources.memory
                                }
                            }
                        }],

                        // ── Fluent Bit sidecar ─────────────────
                        if fb.enabled {
                            [{
                                name: "fluent-bit"
                                image: "\(fb.image.name):\(fb.image.version)"
                                imagePullPolicy: fb.image.pullPolicy

                                securityContext: {
                                    runAsUser:  0
                                    runAsGroup: 0
                                }

                                volumeMounts: [
                                    {
                                        name:      "logs"
                                        mountPath: r.logging.mountPath
                                        readOnly:  true
                                    },
                                    {
                                        name:      "fluent-bit-config"
                                        mountPath: "/fluent-bit/etc/fluent-bit.conf"
                                        subPath:   "fluent-bit.conf"
                                        readOnly:  true
                                    },
                                    {
                                        name:      "fluent-bit-storage"
                                        mountPath: fb.storage.mountPath
                                    },
                                ]

                                resources: fb.resources
                            }]
                        },
                    ])
                    
                    // ── Pod volumes ───────────────────────────
                    volumes: list.Concat([
                        [
                            {
                                name: "config"
                                configMap: name: "\(r.name)-config"
                            },
                            {
                                name: "data"
                                persistentVolumeClaim: claimName: "\(r.name)-data-pvc"
                            },
                        ],

                        if r.logging.enabled && r.logging.pv.enabled {
                            [{
                                name: "logs"
                                persistentVolumeClaim: claimName: "\(r.name)-logs-pvc"
                            }]
                        },

                        if fb.enabled {
                            [
                                {
                                    name: "fluent-bit-config"
                                    configMap: name: "\(r.name)-fluent-bit-config"
                                },
                                {
                                    name: "fluent-bit-storage"
                                    emptyDir: {}
                                },
                            ]
                        },
                    ])
                }
            }
        }
    }
}
