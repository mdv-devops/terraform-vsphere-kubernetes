locals {
  affinity = {
    for component in ["controller", "webhook", "cainjector"] : component => {
      podAntiAffinity = {
        preferredDuringSchedulingIgnoredDuringExecution = [{
          weight = 100
          podAffinityTerm = {
            labelSelector = {
              matchLabels = {
                "app.kubernetes.io/instance"  = var.name
                "app.kubernetes.io/component" = component
              }
            }
            topologyKey = "kubernetes.io/hostname"
          }
        }]
      }
    }
  }
}

data "helm_template" "this" {
  count = var.cert_manager_enabled ? 1 : 0

  name         = var.name
  namespace    = var.namespace
  repository   = var.repository
  chart        = var.chart
  version      = var.cert_manager_helm_version
  kube_version = trimprefix(var.kubernetes_version, "v")

  values = [
    yamlencode({
      replicaCount = var.cert_manager_replicas
      affinity     = local.affinity.controller

      webhook = {
        replicaCount = var.cert_manager_replicas
        affinity     = local.affinity.webhook
      }

      cainjector = {
        replicaCount = var.cert_manager_replicas
        affinity     = local.affinity.cainjector
      }
    }),

    yamlencode(var.cert_manager_helm_values),

    yamlencode({
      namespace = var.namespace

      crds = {
        enabled = true
        keep    = true
      }

      startupapicheck = {
        enabled = false
      }

      prometheus = {
        enabled = var.prometheus_enabled

        servicemonitor = {
          enabled = var.prometheus_enabled
        }

        podmonitor = {
          enabled = false
        }
      }
    })
  ]
}
