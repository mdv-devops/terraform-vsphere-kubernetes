module "prometheus" {
  source = "./addons/prometheus"

  enabled              = var.prometheus_enabled
  helm_version         = var.prometheus_helm_version
  helm_values          = var.prometheus_helm_values
  cluster_name         = var.cluster_name
  kubernetes_version   = var.kubernetes_version
  cert_manager_enabled = var.cert_manager_enabled
  etcd_ca_cert         = base64decode(talos_machine_secrets.this.machine_secrets.certs.etcd.cert)
  etcd_ca_key          = base64decode(talos_machine_secrets.this.machine_secrets.certs.etcd.key)

  control_plane_ips = [
    for node in values(local.control_plane_nodes) : split("/", node.ip_address)[0]
  ]

  kube_proxy_enabled = !(
    var.cni == "cilium" &&
    var.cilium_kube_proxy_replacement
  )
}

resource "terraform_data" "prometheus_operator_restart" {
  count = var.prometheus_enabled ? 1 : 0

  provisioner "local-exec" {
    interpreter = [var.bash_interpreter, "-c"]

    command = <<-EOT
      set -euo pipefail
      umask 077

      kubeconfig_file=$(mktemp)
      trap 'rm -f "$kubeconfig_file"' EXIT

      printf '%s' "$KUBECONFIG_CONTENT" > "$kubeconfig_file"
      unset KUBECONFIG_CONTENT

      export KUBECONFIG="$kubeconfig_file"

      selector="app.kubernetes.io/component=prometheus-operator,app.kubernetes.io/instance=$PROMETHEUS_RELEASE"

      echo "=== Restart Prometheus Operator ==="

      deployment=$(kubectl -n "$PROMETHEUS_NAMESPACE" get deployments -l "$selector" -o name)

      if [[ -z "$deployment" || "$deployment" == *$'\n'* ]]; then
        echo "ERROR: Expected exactly one Prometheus Operator deployment" >&2
        exit 1
      fi

      echo "Deployment: $deployment"

      kubectl -n "$PROMETHEUS_NAMESPACE" rollout restart "$deployment"
      kubectl -n "$PROMETHEUS_NAMESPACE" rollout status "$deployment" --timeout=300s

      echo "SUCCESS: Prometheus Operator restarted"
    EOT

    environment = {
      KUBECONFIG_CONTENT   = talos_cluster_kubeconfig.this.kubeconfig_raw
      PROMETHEUS_NAMESPACE = module.prometheus.namespace
      PROMETHEUS_RELEASE   = module.prometheus.release_name
    }

    quiet = true
  }

  depends_on = [
    terraform_data.sync_manifests
  ]
}
