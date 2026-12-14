data "helm_template" "this" {
  count = var.enabled ? 1 : 0

  name         = var.name
  namespace    = var.namespace
  repository   = var.repository
  chart        = var.chart
  version      = var.helm_version
  kube_version = trimprefix(var.kubernetes_version, "v")

  include_crds = false

  values = [
    yamlencode({
      grafana = {
        enabled = false
      }

      prometheus = {
        prometheusSpec = {
          serviceMonitorSelectorNilUsesHelmValues = false
          serviceMonitorSelector                  = {}
          serviceMonitorNamespaceSelector         = {}

          podMonitorSelectorNilUsesHelmValues = false
          podMonitorSelector                  = {}
          podMonitorNamespaceSelector         = {}

          ruleSelectorNilUsesHelmValues = false
          ruleSelector                  = {}
          ruleNamespaceSelector         = {}

          scrapeConfigSelectorNilUsesHelmValues = false
          scrapeConfigSelector                  = {}
          scrapeConfigNamespaceSelector         = {}
        }
      }
    }),

    yamlencode(var.helm_values),

    yamlencode({
      crds = {
        enabled = false

        upgradeJob = {
          enabled = false
        }
      }

      prometheusOperator = {
        tls = {
          enabled = var.cert_manager_enabled
        }

        admissionWebhooks = {
          enabled = var.cert_manager_enabled

          patch = {
            enabled = false
          }

          certManager = {
            enabled = var.cert_manager_enabled
          }
        }
      }

      kubeEtcd = {
        endpoints = var.control_plane_ips

        service = {
          port       = 2383
          targetPort = 2383
        }

        serviceMonitor = {
          scheme        = "https"
          authorization = null

          tlsConfig = {
            insecureSkipVerify = false

            ca = {
              secret = {
                name = "prometheus-etcd-client"
                key  = "ca.crt"
              }
            }

            cert = {
              secret = {
                name = "prometheus-etcd-client"
                key  = "tls.crt"
              }
            }

            keySecret = {
              name = "prometheus-etcd-client"
              key  = "tls.key"
            }
          }
        }
      }

      prometheus = {
        prometheusSpec = {
          externalLabels = {
            cluster = var.cluster_name
          }
        }
      }

      kubeProxy = {
        enabled = var.kube_proxy_enabled
      }

      defaultRules = {
        rules = {
          kubeProxy = var.kube_proxy_enabled
        }
      }
    })
  ]
}
