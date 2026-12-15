module "cilium" {
  source = "./addons/cilium"

  enabled                = var.cni == "cilium"
  helm_version           = var.cilium_helm_version
  helm_values            = var.cilium_helm_values
  kubernetes_version     = var.kubernetes_version
  operator_replicas      = var.cilium_operator_replicas
  kube_proxy_replacement = var.cilium_kube_proxy_replacement
  hubble_enabled         = var.cilium_hubble_enabled
  hubble_ui_enabled      = var.cilium_hubble_ui_enabled
  gateway_api_enabled    = var.cilium_gateway_api_enabled
  prometheus_enabled     = var.prometheus_enabled
}
