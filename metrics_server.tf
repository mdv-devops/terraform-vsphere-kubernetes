module "metrics_server" {
  source = "./addons/metrics-server"

  metrics_server_enabled              = var.metrics_server_enabled
  metrics_server_helm_version         = var.metrics_server_helm_version
  metrics_server_replicas             = var.metrics_server_replicas
  metrics_server_kubelet_insecure_tls = !var.talos_ccm_enabled
  prometheus_enabled                  = var.prometheus_enabled
}
