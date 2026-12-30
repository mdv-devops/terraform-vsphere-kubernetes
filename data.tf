data "vsphere_datacenter" "this" {
  name = var.vsphere_datacenter
}

data "vsphere_datastore" "this" {
  name          = var.vsphere_datastore
  datacenter_id = data.vsphere_datacenter.this.id
}

data "vsphere_network" "this" {
  name          = var.vsphere_network
  datacenter_id = data.vsphere_datacenter.this.id
}

data "vsphere_resource_pool" "this" {
  name          = var.vsphere_resource_pool
  datacenter_id = data.vsphere_datacenter.this.id
}

data "vsphere_virtual_machine" "this" {
  name          = var.talos_template_name
  datacenter_id = data.vsphere_datacenter.this.id
}

locals {
  prometheus_operator_crds_config_patches = var.prometheus_operator_crds_enabled ? [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeExternalManifestConfig"
      name       = "prometheus-operator-crds"
      url        = "https://github.com/prometheus-operator/prometheus-operator/releases/download/${var.prometheus_operator_crds_version}/stripped-down-crds.yaml"
    })
  ] : []

  initial_config_patches = {
    for name, node in local.nodes :
    name => concat(
      [
        yamlencode({
          machine = {
            sysctls = {
              "net.ipv6.conf.${var.talos_network_interface}.disable_ipv6" = var.ipv6_enabled ? "0" : "1"
            }

            network = {
              interfaces = [
                merge(
                  {
                    interface = var.talos_network_interface
                    addresses = [node.ip_address]
                    routes = [{
                      network = "0.0.0.0/0"
                      gateway = node.gateway
                    }]
                  },
                  node.role == "controlplane" && var.control_plane_vip != null ? {
                    vip = {
                      ip = var.control_plane_vip
                    }
                  } : {}
                )
              ]
            }

            time = {
              servers = var.ntp_servers
            }
          }
        }),

        yamlencode({
          apiVersion = "v1alpha1"
          kind       = "ResolverConfig"

          nameservers = [
            for dns in node.dns : {
              address = dns
            }
          ]
        }),

        yamlencode({
          apiVersion = "v1alpha1"
          kind       = "HostnameConfig"

          hostname = name
          auto     = "off"
        })
      ],

      module.talos_ccm.kubelet_config_patches,

      node.role == "controlplane" ? [
        yamlencode({
          apiVersion = "v1alpha1"
          kind       = "KubeTalosAPIAccessConfig"

          allowedRoles = concat(
            ["os:reader"],
            var.etcd_backup_enabled ? ["os:etcd:backup"] : []
          )

          allowedKubernetesNamespaces = concat(
            ["kube-system"],
            var.etcd_backup_enabled ? ["etcd-backup"] : []
          )
        })
      ] : [],

      node.role == "controlplane" && var.cni == "flannel" ? [
        yamlencode({
          apiVersion  = "v1alpha1"
          kind        = "KubeFlannelCNIConfig"
          backendType = "vxlan"
          backendPort = var.flannel_backend_port
        })
      ] : [],

      node.role == "controlplane" && var.cni == "cilium" ? [
        yamlencode({
          apiVersion = "v1alpha1"
          kind       = "KubeFlannelCNIConfig"
          "$patch"   = "delete"
        })
      ] : [],

      node.role == "controlplane" && var.cni == "cilium" && var.cilium_kube_proxy_replacement ? [
        yamlencode({
          apiVersion = "v1alpha1"
          kind       = "KubeProxyConfig"
          enabled    = false
        })
      ] : [],

      node.role == "controlplane" ? module.prometheus.control_plane_config_patches : []
    )
  }
}

data "talos_machine_configuration" "initial" {
  for_each = local.nodes

  cluster_name       = var.cluster_name
  cluster_endpoint   = var.cluster_endpoint
  machine_type       = each.value.role
  talos_version      = talos_machine_secrets.this.talos_version
  kubernetes_version = var.kubernetes_version
  machine_secrets    = talos_machine_secrets.this.machine_secrets

  config_patches = local.initial_config_patches[each.key]
}

data "talos_machine_configuration" "this" {
  for_each = local.nodes

  cluster_name       = var.cluster_name
  cluster_endpoint   = var.cluster_endpoint
  machine_type       = each.value.role
  talos_version      = talos_machine_secrets.this.talos_version
  kubernetes_version = var.kubernetes_version
  machine_secrets    = talos_machine_secrets.this.machine_secrets

  config_patches = concat(
    local.initial_config_patches[each.key],
    each.value.role == "controlplane" ? concat(
      module.gateway_api.config_patches,
      module.cilium.config_patches,
      module.talos_ccm.config_patches,
      module.metrics_server.config_patches,
      module.cert_manager.config_patches,
      module.metallb.config_patches,
      local.prometheus_operator_crds_config_patches,
      module.prometheus.config_patches,
      module.etcd_backup.config_patches
    ) : []
  )
}

data "talos_client_configuration" "this" {
  cluster_name         = var.cluster_name
  client_configuration = talos_machine_secrets.this.client_configuration

  endpoints = [
    for name, node in local.control_plane_nodes :
    split("/", node.ip_address)[0]
  ]

  nodes = [
    for name, node in local.nodes :
    split("/", node.ip_address)[0]
  ]
}
