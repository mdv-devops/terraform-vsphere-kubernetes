module "kubernetes" {
  source = "../.."

  providers = {
    vsphere = vsphere
    talos   = talos
  }

  bash_interpreter = var.bash_interpreter

  vsphere_datacenter      = var.vsphere_datacenter
  vsphere_compute_cluster = var.vsphere_compute_cluster
  vsphere_datastore       = var.vsphere_datastore
  vsphere_network         = var.vsphere_network
  vsphere_resource_pool   = var.vsphere_resource_pool
  vsphere_folder          = var.vsphere_folder
  talos_template_name     = var.talos_template_name

  cluster_name       = var.cluster_name
  control_plane_vip  = var.control_plane_vip
  cluster_endpoint   = "https://${var.control_plane_vip}:6443"
  talos_version      = var.talos_version
  kubernetes_version = var.kubernetes_version
  ntp_servers        = var.ntp_servers
  ipv6_enabled       = var.ipv6_enabled

  # Node pools
  control_plane_nodepools = var.control_plane_nodepools
  worker_nodepools        = var.worker_nodepools

  # Node anti-affinity
  control_plane_anti_affinity = var.control_plane_anti_affinity
  worker_anti_affinity        = var.worker_anti_affinity

  # Destroy cluster
  cluster_destroy_guard                 = var.cluster_destroy_guard
  node_drain_delete_emptydir_data_guard = var.node_drain_delete_emptydir_data_guard

  # Talos CCM
  talos_ccm_enabled      = var.talos_ccm_enabled
  talos_ccm_helm_version = var.talos_ccm_helm_version
  talos_ccm_replicas     = var.talos_ccm_replicas

  # Metrics Server
  metrics_server_enabled      = var.metrics_server_enabled
  metrics_server_helm_version = var.metrics_server_helm_version
  metrics_server_replicas     = var.metrics_server_replicas

  # cert-manager
  cert_manager_enabled      = var.cert_manager_enabled
  cert_manager_helm_version = var.cert_manager_helm_version
  cert_manager_replicas     = var.cert_manager_replicas
  cert_manager_helm_values  = var.cert_manager_helm_values

  # MetalLB
  metallb_enabled           = var.metallb_enabled
  metallb_helm_version      = var.metallb_helm_version
  metallb_helm_values       = var.metallb_helm_values
  metallb_ip_address_pools  = var.metallb_ip_address_pools
  metallb_l2_advertisements = var.metallb_l2_advertisements

  # Kubernetes Gateway API
  gateway_api_version = var.gateway_api_version

  # Cilium
  cni                                = var.cni
  cilium_helm_version                = var.cilium_helm_version
  cilium_helm_values                 = var.cilium_helm_values
  cilium_operator_replicas           = var.cilium_operator_replicas
  cilium_kube_proxy_replacement      = var.cilium_kube_proxy_replacement
  cilium_hubble_enabled              = var.cilium_hubble_enabled
  cilium_hubble_ui_enabled           = var.cilium_hubble_ui_enabled
  cilium_gateway_api_enabled         = var.cilium_gateway_api_enabled
  cilium_load_balancer_ip_pools      = var.cilium_load_balancer_ip_pools
  cilium_gateway_access_logs_enabled = var.cilium_gateway_access_logs_enabled

  # Prometheus
  prometheus_enabled      = var.prometheus_enabled
  prometheus_helm_version = var.prometheus_helm_version
  prometheus_helm_values  = var.prometheus_helm_values

  # etcd Backup
  etcd_backup_enabled       = var.etcd_backup_enabled
  etcd_backup_schedule      = var.etcd_backup_schedule
  etcd_backup_s3_endpoint   = var.etcd_backup_s3_endpoint
  etcd_backup_s3_bucket     = var.etcd_backup_s3_bucket
  etcd_backup_s3_region     = var.etcd_backup_s3_region
  etcd_backup_s3_access_key = var.etcd_backup_s3_access_key
  etcd_backup_s3_secret_key = var.etcd_backup_s3_secret_key

  # Initial addon rebalance
  rebalance_addons_enabled = var.rebalance_addons_enabled
  rebalance_addons_timeout = var.rebalance_addons_timeout
}
