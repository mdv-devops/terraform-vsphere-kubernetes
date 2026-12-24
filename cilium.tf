module "cilium" {
  source = "./addons/cilium"

  cilium_enabled                     = var.cni == "cilium"
  kubernetes_version                 = var.kubernetes_version
  prometheus_enabled                 = var.prometheus_enabled
  cilium_helm_version                = var.cilium_helm_version
  cilium_helm_values                 = var.cilium_helm_values
  cilium_operator_replicas           = var.cilium_operator_replicas
  cilium_kube_proxy_replacement      = var.cilium_kube_proxy_replacement
  cilium_hubble_enabled              = var.cilium_hubble_enabled
  cilium_hubble_ui_enabled           = var.cilium_hubble_ui_enabled
  cilium_gateway_api_enabled         = var.cilium_gateway_api_enabled
  cilium_load_balancer_ip_pools      = var.cilium_load_balancer_ip_pools
  cilium_gateway_access_logs_enabled = var.cilium_gateway_access_logs_enabled
}
