module "cert_manager" {
  source = "./addons/cert-manager"

  cert_manager_enabled      = var.cert_manager_enabled
  cert_manager_helm_version = var.cert_manager_helm_version
  cert_manager_helm_values  = var.cert_manager_helm_values
  cert_manager_replicas     = var.cert_manager_replicas
  kubernetes_version        = var.kubernetes_version
  prometheus_enabled        = var.prometheus_enabled
}
