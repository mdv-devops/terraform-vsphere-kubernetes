module "cert_manager" {
  source = "./addons/cert-manager"

  enabled            = var.cert_manager_enabled
  helm_version       = var.cert_manager_helm_version
  replicas           = var.cert_manager_replicas
  helm_values        = var.cert_manager_helm_values
  kubernetes_version = var.kubernetes_version
  prometheus_enabled = var.prometheus_enabled
}
