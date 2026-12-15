locals {
  helm_kubeconfig = yamldecode(
    talos_cluster_kubeconfig.this.kubeconfig_raw
  )
}

provider "helm" {
  alias = "cluster"

  kubernetes = {
    host = var.cluster_endpoint

    cluster_ca_certificate = base64decode(
      local.helm_kubeconfig.clusters[0].cluster["certificate-authority-data"]
    )

    client_certificate = base64decode(
      local.helm_kubeconfig.users[0].user["client-certificate-data"]
    )

    client_key = base64decode(
      local.helm_kubeconfig.users[0].user["client-key-data"]
    )
  }
}
