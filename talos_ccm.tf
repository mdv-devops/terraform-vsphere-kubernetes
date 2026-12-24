module "talos_ccm" {
  source = "./addons/talos-ccm"

  talos_ccm_enabled      = var.talos_ccm_enabled
  talos_ccm_helm_version = var.talos_ccm_helm_version
  talos_ccm_replicas     = var.talos_ccm_replicas
}
