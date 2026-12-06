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
      frrk8s = {
        enabled  = false
        external = false
      }
      speaker = {
        frr = {
          enabled = false
        }
      }
    }),
    yamlencode(var.helm_values),
    yamlencode({
      crds = {
        enabled = true
      }
    })
  ]
}
