module "talos_ccm" {
  source = "./addons/talos-ccm"

  enabled      = var.talos_ccm_enabled
  helm_version = var.talos_ccm_helm_version
  replicas     = var.talos_ccm_replicas
}
