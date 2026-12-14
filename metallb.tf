module "metallb" {
  source = "./addons/metallb"

  enabled                    = var.metallb_enabled
  helm_version               = var.metallb_helm_version
  helm_values                = var.metallb_helm_values
  ip_address_pools           = var.metallb_ip_address_pools
  l2_advertisements          = var.metallb_l2_advertisements
  kubernetes_version         = var.kubernetes_version
  prometheus_enabled         = var.prometheus_enabled
  prometheus_namespace       = module.prometheus.namespace
  prometheus_service_account = module.prometheus.service_account_name
}
