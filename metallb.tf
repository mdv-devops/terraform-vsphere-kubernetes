module "metallb" {
  source = "./addons/metallb"

  metallb_enabled            = var.metallb_enabled
  metallb_helm_version       = var.metallb_helm_version
  metallb_helm_values        = var.metallb_helm_values
  metallb_ip_address_pools   = var.metallb_ip_address_pools
  metallb_l2_advertisements  = var.metallb_l2_advertisements
  kubernetes_version         = var.kubernetes_version
  prometheus_enabled         = var.prometheus_enabled
  prometheus_namespace       = module.prometheus.namespace
  prometheus_service_account = module.prometheus.service_account_name
}
