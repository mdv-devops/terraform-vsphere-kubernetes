data "helm_template" "this" {
  count = var.cilium_enabled ? 1 : 0

  name         = var.name
  namespace    = var.namespace
  repository   = var.repository
  chart        = var.chart
  version      = var.cilium_helm_version
  kube_version = trimprefix(var.kubernetes_version, "v")

  include_crds = true

  values = [
    yamlencode({
      rollOutCiliumPods = true

      updateStrategy = {
        type = "RollingUpdate"

        rollingUpdate = {
          maxUnavailable = 1
        }
      }

      bpf = {
        hostLegacyRouting = true
      }

      envoy = {
        updateStrategy = {
          type = "RollingUpdate"

          rollingUpdate = {
            maxUnavailable = 1
          }
        }
      }

      operator = {
        replicas    = var.cilium_operator_replicas
        rollOutPods = true

        affinity = {
          podAntiAffinity = {
            requiredDuringSchedulingIgnoredDuringExecution = []

            preferredDuringSchedulingIgnoredDuringExecution = [
              {
                weight = 100

                podAffinityTerm = {
                  topologyKey = "kubernetes.io/hostname"

                  labelSelector = {
                    matchLabels = {
                      "io.cilium/app" = "operator"
                    }
                  }
                }
              }
            ]
          }
        }
      }

      bgpControlPlane = {
        enabled = false
      }

      certgen = {
        ttlSecondsAfterFinished = 600
      }
    }),

    yamlencode(var.cilium_helm_values),

    yamlencode({
      defaultLBServiceIPAM = "none"

      ipam = {
        mode = "kubernetes"
      }

      kubeProxyReplacement = tostring(var.cilium_kube_proxy_replacement)

      k8sServiceHost = "localhost"
      k8sServicePort = "7445"

      cgroup = {
        autoMount = {
          enabled = false
        }

        hostRoot = "/sys/fs/cgroup"
      }

      securityContext = {
        capabilities = {
          ciliumAgent = [
            "CHOWN",
            "KILL",
            "NET_ADMIN",
            "NET_RAW",
            "IPC_LOCK",
            "SYS_ADMIN",
            "SYS_RESOURCE",
            "DAC_OVERRIDE",
            "FOWNER",
            "SETGID",
            "SETUID",
            "SYSLOG"
          ]

          cleanCiliumState = [
            "NET_ADMIN",
            "SYS_ADMIN",
            "SYS_RESOURCE"
          ]
        }
      }

      cni = {
        install   = true
        uninstall = false
        exclusive = true
      }

      prometheus = {
        enabled = var.prometheus_enabled

        serviceMonitor = {
          enabled        = var.prometheus_enabled
          trustCRDsExist = var.prometheus_enabled
        }
      }

      envoy = {
        prometheus = {
          enabled = var.prometheus_enabled

          serviceMonitor = {
            enabled = var.prometheus_enabled
          }
        }
      }

      operator = {
        prometheus = {
          enabled = var.prometheus_enabled

          serviceMonitor = {
            enabled = var.prometheus_enabled
          }
        }
      }

      l2announcements = {
        enabled = local.gateway_lb_enabled
      }

      hubble = {
        enabled = var.cilium_hubble_enabled

        metrics = {
          serviceMonitor = {
            enabled = var.prometheus_enabled && var.cilium_hubble_enabled
          }
        }

        relay = {
          enabled = var.cilium_hubble_enabled

          prometheus = {
            enabled = var.prometheus_enabled && var.cilium_hubble_enabled

            serviceMonitor = {
              enabled = var.prometheus_enabled && var.cilium_hubble_enabled
            }
          }
        }

        ui = {
          enabled = var.cilium_hubble_ui_enabled
        }

        tls = {
          auto = {
            method = "cronJob"
          }
        }
      }

      gatewayAPI = {
        enabled = var.cilium_gateway_api_enabled
        gatewayClass = {
          create = var.cilium_gateway_api_enabled && !local.gateway_lb_enabled
        }
      }
    })
  ]
}
