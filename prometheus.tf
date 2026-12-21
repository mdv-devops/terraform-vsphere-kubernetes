module "prometheus" {
  source = "./addons/prometheus"

  prometheus_enabled      = var.prometheus_enabled
  prometheus_helm_version = var.prometheus_helm_version
  prometheus_helm_values  = var.prometheus_helm_values
  cluster_name            = var.cluster_name
  kubernetes_version      = var.kubernetes_version
  etcd_ca_cert            = base64decode(talos_machine_secrets.this.machine_secrets.certs.etcd.cert)
  etcd_ca_key             = base64decode(talos_machine_secrets.this.machine_secrets.certs.etcd.key)

  control_plane_ips = [
    for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]
  ]

  kube_proxy_enabled = !(
    var.cni == "cilium" &&
    var.cilium_kube_proxy_replacement
  )
}

resource "helm_release" "prometheus" {
  count = var.prometheus_enabled ? 1 : 0

  provider = helm.cluster

  name       = module.prometheus.release_name
  namespace  = module.prometheus.namespace
  repository = module.prometheus.repository
  chart      = module.prometheus.chart
  version    = var.prometheus_helm_version

  values = module.prometheus.helm_values

  create_namespace = false
  skip_crds        = true

  wait          = true
  wait_for_jobs = true
  atomic        = true
  timeout       = 900

  depends_on = [
    terraform_data.sync_manifests,
    terraform_data.worker_decommission
  ]
}
