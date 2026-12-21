data "helm_template" "this" {
  count = var.metrics_server_enabled ? 1 : 0

  name       = var.name
  namespace  = var.namespace
  repository = var.repository
  chart      = var.chart
  version    = var.metrics_server_helm_version

  values = [
    yamlencode({
      replicas = var.metrics_server_replicas
    }),

    yamlencode(var.metrics_server_helm_values),

    yamlencode({
      args = var.metrics_server_kubelet_insecure_tls ? [
        "--kubelet-insecure-tls"
      ] : []

      metrics = {
        enabled = var.prometheus_enabled
      }

      serviceMonitor = {
        enabled = var.prometheus_enabled
      }
    })
  ]
}
