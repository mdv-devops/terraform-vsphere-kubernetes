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
  count = var.enabled ? 1 : 0

  name         = var.name
  namespace    = var.namespace
  repository   = var.repository
  chart        = var.chart
  version      = var.helm_version
  kube_version = trimprefix(var.kubernetes_version, "v")

  values = [
    yamlencode({
      replicaCount = var.replicas
      affinity     = local.affinity.controller

      webhook = {
        replicaCount = var.replicas
        affinity     = local.affinity.webhook
      }

      cainjector = {
        replicaCount = var.replicas
        affinity     = local.affinity.cainjector
      }
    }),

    yamlencode(var.helm_values),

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
