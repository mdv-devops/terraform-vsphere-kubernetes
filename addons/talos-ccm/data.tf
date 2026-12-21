data "helm_template" "this" {
  count = var.talos_ccm_enabled ? 1 : 0

  name       = var.name
  namespace  = var.namespace
  repository = var.repository
  chart      = var.chart
  version    = var.talos_ccm_helm_version

  values = [
    yamlencode({
      replicaCount = var.talos_ccm_replicas

      enabledControllers = [
        "node-csr-approval"
      ]

      nodeSelector = {
        "node-role.kubernetes.io/control-plane" = ""
      }

      affinity = {
        podAntiAffinity = {
          preferredDuringSchedulingIgnoredDuringExecution = [
            {
              weight = 100
              podAffinityTerm = {
                labelSelector = {
                  matchLabels = {
                    "app.kubernetes.io/name" = "talos-cloud-controller-manager"
                  }
                }
                topologyKey = "kubernetes.io/hostname"
              }
            }
          ]
        }
      }

      resources = {
        requests = {
          cpu    = "50m"
          memory = "64Mi"
        }
        limits = {
          memory = "128Mi"
        }
      }

      logVerbosityLevel = 2
    })
  ]
}
