#=============== Vsphere ===============

variable "vsphere_datacenter" {
  type = string
}
variable "vsphere_datastore" {
  type = string
}
variable "vsphere_network" {
  type = string
}
variable "vsphere_resource_pool" {
  type = string
}
variable "vsphere_folder" {
  type = string
}

variable "vsphere_compute_cluster" {
  description = "Name or inventory path of the vSphere compute cluster."
  type        = string
  default     = null
}

#=============== Cluster ===============

variable "kubernetes_version" {
  description = "Kubernetes version"
  type        = string
  default     = "v1.37.0"
}
variable "talos_template_name" {
  description = "Existing Talos vSphere VM template name"
  type        = string
}
variable "cluster_name" {
  type = string
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*[a-z0-9]$", var.cluster_name))
    error_message = "cluster_name must be a lowercase DNS-style name of at least two characters."
  }
}
variable "cluster_endpoint" {
  description = "Kubernetes API URL, e.g. https://192.168.43.10:6443"
  type        = string
}
variable "talos_version" {
  type    = string
  default = "v1.14.6"
}
variable "talos_network_interface" {
  type    = string
  default = "eth0"
}
variable "ntp_servers" {
  type = list(string)
}
variable "talos_machine_configuration_apply_mode" {
  type    = string
  default = "no_reboot"
  validation {
    condition     = contains(["auto", "no_reboot", "staged"], var.talos_machine_configuration_apply_mode)
    error_message = "Apply mode must be auto, no_reboot, or staged."
  }
}
variable "control_plane_vip" {
  description = "Virtual IP address for the Kubernetes API"
  type        = string
  default     = null
}
variable "control_plane_nodepools" {
  type = list(object({
    cpu_hot_add_enabled    = optional(bool, false)
    memory_hot_add_enabled = optional(bool, false)
    nodes = map(object({
      cpu        = number
      memory_mb  = number
      disk_gb    = number
      ip_address = string
      gateway    = string
      dns        = list(string)
    }))
  }))
  validation {
    condition     = sum([for pool in var.control_plane_nodepools : length(pool.nodes)]) > 0
    error_message = "At least one control-plane node is required."
  }
}
variable "worker_nodepools" {
  type = list(object({
    cpu_hot_add_enabled    = optional(bool, false)
    memory_hot_add_enabled = optional(bool, false)
    nodes = map(object({
      cpu        = number
      memory_mb  = number
      disk_gb    = number
      ip_address = string
      gateway    = string
      dns        = list(string)
    }))
  }))
  default = []
}
variable "flannel_backend_port" {
  description = "UDP port for Flannel VXLAN"
  type        = number
  default     = 8472

  validation {
    condition     = var.flannel_backend_port >= 1 && var.flannel_backend_port <= 65535
    error_message = "Flannel backend port must be between 1 and 65535."
  }
}
variable "ipv6_enabled" {
  description = "Enable IPv6 networking on Talos nodes."
  type        = bool
  default     = true
}

variable "control_plane_anti_affinity" {
  description = "VM anti-affinity policy for control plane nodes."
  type        = string
  default     = "disabled"
  nullable    = false

  validation {
    condition     = contains(["disabled", "preferred", "required"], var.control_plane_anti_affinity)
    error_message = "control_plane_anti_affinity must be disabled, preferred, or required."
  }
}

variable "worker_anti_affinity" {
  description = "VM anti-affinity policy for worker nodes."
  type        = string
  default     = "disabled"
  nullable    = false

  validation {
    condition     = contains(["disabled", "preferred", "required"], var.worker_anti_affinity)
    error_message = "worker_anti_affinity must be disabled, preferred, or required."
  }
}

#=============== Delete cluster ===============

variable "node_drain_delete_emptydir_data_guard" {
  description = "Protect pods using emptyDir volumes from eviction during node drain. Disable to allow deletion of emptyDir data."
  type        = bool
  default     = true
}
variable "cluster_destroy_guard" {
  description = "Enable cluster destruction safeguards."
  type        = bool
  default     = true
}

#=============== Cluster Upgrade ===============

variable "bash_interpreter" {
  description = "Bash interpreter used by Talos lifecycle scripts"
  type        = string
  default     = "bash"
  nullable    = false

  validation {
    condition     = trimspace(var.bash_interpreter) != ""
    error_message = "bash_interpreter must not be empty."
  }
}

#=============== Metrics Server ===============

variable "metrics_server_enabled" {
  description = "Enable Metrics Server"
  type        = bool
  default     = true
}

variable "metrics_server_helm_version" {
  description = "Metrics Server Helm chart version"
  type        = string
  default     = "3.14.0"
}

variable "metrics_server_replicas" {
  description = "Number of Metrics Server replicas"
  type        = number
  default     = 2

  validation {
    condition     = var.metrics_server_replicas >= 1
    error_message = "Metrics Server replicas must be at least 1."
  }
}

#=============== Talos CCM ===============

variable "talos_ccm_enabled" {
  description = "Enable Talos Cloud Controller Manager for kubelet CSR approval"
  type        = bool
  default     = false
}

variable "talos_ccm_helm_version" {
  description = "Talos CCM Helm chart version"
  type        = string
  default     = "0.5.8"
}

variable "talos_ccm_replicas" {
  description = "Number of Talos CCM replicas"
  type        = number
  default     = 2

  validation {
    condition     = var.talos_ccm_replicas >= 1 && floor(var.talos_ccm_replicas) == var.talos_ccm_replicas
    error_message = "Talos CCM replicas must be a positive integer."
  }
}

#=============== cert-manager ===============

variable "cert_manager_enabled" {
  description = "Enable cert-manager"
  type        = bool
  default     = false
}

variable "cert_manager_helm_version" {
  description = "cert-manager Helm chart version"
  type        = string
  default     = "v1.21.3"
}

variable "cert_manager_replicas" {
  description = "Number of replicas for each cert-manager component"
  type        = number
  default     = 2

  validation {
    condition     = var.cert_manager_replicas >= 1 && floor(var.cert_manager_replicas) == var.cert_manager_replicas
    error_message = "cert-manager replicas must be a positive integer."
  }
}

variable "cert_manager_helm_values" {
  description = "Additional cert-manager Helm values"
  type        = any
  default     = {}
}

#=============== Addon rebalance ===============

variable "rebalance_addons_enabled" {
  description = "Restart replicated Deployments across all namespaces once after cluster bootstrap."
  type        = bool
  default     = true
}

variable "rebalance_addons_timeout" {
  description = "Timeout in seconds (with s suffix) for each Deployment rollout."
  type        = string
  default     = "300s"

  validation {
    condition     = can(regex("^[1-9][0-9]*s$", var.rebalance_addons_timeout))
    error_message = "rebalance_addons_timeout must be a positive duration in seconds, e.g. 300s."
  }
}

#=============== MetalLB ===============

variable "metallb_enabled" {
  description = "Enable MetalLB"
  type        = bool
  default     = false
}

variable "metallb_helm_version" {
  description = "MetalLB Helm chart version"
  type        = string
  default     = "0.16.2"
}

variable "metallb_helm_values" {
  description = "Additional MetalLB Helm values"
  type        = any
  default     = {}
}

variable "metallb_ip_address_pools" {
  description = "MetalLB IP address pools."

  type = map(object({
    addresses       = list(string)
    auto_assign     = optional(bool, true)
    avoid_buggy_ips = optional(bool, false)
  }))

  default = {}

  validation {
    condition = alltrue([
      for pool in values(var.metallb_ip_address_pools) :
      length(pool.addresses) > 0
    ])

    error_message = "Each MetalLB pool must contain at least one address or range."
  }

  validation {
    condition = alltrue(flatten([
      for pool in values(var.metallb_ip_address_pools) : [
        for address in pool.addresses :
        can(cidrhost(address, 0)) || try(
          length(split("-", address)) == 2 &&
          (
            (
              can(cidrnetmask("${split("-", address)[0]}/32")) &&
              can(cidrnetmask("${split("-", address)[1]}/32"))
            ) ||
            (
              strcontains(split("-", address)[0], ":") &&
              strcontains(split("-", address)[1], ":") &&
              can(cidrhost("${split("-", address)[0]}/128", 0)) &&
              can(cidrhost("${split("-", address)[1]}/128", 0))
            )
          ),
          false
        )
      ]
    ]))

    error_message = "MetalLB pool addresses must be valid IPv4 or IPv6 CIDRs or IP ranges with matching address families."
  }
}

variable "metallb_l2_advertisements" {
  description = "MetalLB L2 advertisements. An empty pool list selects all pools."
  type = map(object({
    ip_address_pools = optional(list(string), [])
    interfaces       = optional(list(string), [])
    node_selectors = optional(list(object({
      matchLabels = optional(map(string), {})
      matchExpressions = optional(list(object({
        key      = string
        operator = string
        values   = optional(list(string), [])
      })), [])
    })), [])
  }))
  default = {}
  validation {
    condition = alltrue(flatten([
      for advertisement in values(var.metallb_l2_advertisements) : [
        for pool in advertisement.ip_address_pools : contains(keys(var.metallb_ip_address_pools), pool)
      ]
    ]))
    error_message = "L2 advertisements must reference pools defined in ip_address_pools."
  }
}

#======= Kubernetes Gateway API ========
variable "gateway_api_version" {
  description = "Gateway API CRDs version."
  type        = string
  default     = "v1.6.3"

  validation {
    condition     = can(regex("^v[0-9]+\\.[0-9]+\\.[0-9]+$", var.gateway_api_version))
    error_message = "Gateway API version must use the vX.Y.Z format."
  }
}

#=============== Cilium ===============

variable "cni" {
  description = "Container Network Interface used by the cluster."
  type        = string
  default     = "flannel"

  validation {
    condition     = contains(["flannel", "cilium"], var.cni)
    error_message = "CNI must be either flannel or cilium."
  }
}

variable "cilium_helm_version" {
  description = "Cilium Helm chart version."
  type        = string
  default     = "1.20.5"
}

variable "cilium_helm_values" {
  description = "Additional Cilium Helm values."
  type        = any
  default     = {}
}

variable "cilium_operator_replicas" {
  description = "Number of Cilium operator replicas."
  type        = number
  default     = 2

  validation {
    condition     = var.cilium_operator_replicas >= 1 && floor(var.cilium_operator_replicas) == var.cilium_operator_replicas
    error_message = "Cilium operator replicas must be a positive integer."
  }
}

variable "cilium_kube_proxy_replacement" {
  description = "Enable Cilium kube-proxy replacement."
  type        = bool
  default     = true
}

variable "cilium_hubble_enabled" {
  description = "Enable Hubble and Hubble Relay."
  type        = bool
  default     = true
}

variable "cilium_hubble_ui_enabled" {
  description = "Enable Hubble UI."
  type        = bool
  default     = true

  validation {
    condition     = !var.cilium_hubble_ui_enabled || var.cilium_hubble_enabled
    error_message = "Hubble UI requires Hubble to be enabled."
  }
}

variable "cilium_gateway_api_enabled" {
  description = "Enable Cilium Gateway API support."
  type        = bool
  default     = true

  validation {
    condition     = !var.cilium_gateway_api_enabled || var.cilium_kube_proxy_replacement
    error_message = "Cilium Gateway API requires kube-proxy replacement."
  }
}

#===== Cilium Gateway configuration =====

variable "cilium_load_balancer_ip_pools" {
  description = "Cilium LoadBalancer IP address pools."
  type = map(object({
    blocks = list(object({
      start = string
      stop  = string
    }))
    disabled = optional(bool, false)
    service_selector = optional(object({
      matchLabels = optional(map(string), {})
      matchExpressions = optional(list(object({
        key      = string
        operator = string
        values   = optional(list(string), [])
      })), [])
    }))
  }))
  default = {}

  validation {
    condition     = alltrue([for pool in values(var.cilium_load_balancer_ip_pools) : length(pool.blocks) > 0])
    error_message = "Each Cilium pool must contain at least one address range."
  }
}

variable "cilium_gateway_access_logs_enabled" {
  description = "Enable JSON access logs for Cilium Gateway API."
  type        = bool
  default     = false
}

#=============== Prometheus ===============

variable "prometheus_enabled" {
  description = "Enable kube-prometheus-stack"
  type        = bool
  default     = false
}

variable "prometheus_helm_version" {
  description = "Version of the kube-prometheus-stack Helm chart"
  type        = string
  default     = "94.6.0"
}

variable "prometheus_helm_values" {
  description = "Additional Helm values for kube-prometheus-stack"
  type        = any
  default     = {}
}

#============= Prometheus CRDS =============

variable "prometheus_operator_crds_enabled" {
  description = "Enable Prometheus Operator CRDs."
  type        = bool
  default     = true
}

variable "prometheus_operator_crds_version" {
  description = "Version of Prometheus Operator CRDs."
  type        = string
  default     = "v0.95.2"
}

#=============== etcd Backup ===============

variable "etcd_backup_enabled" {
  description = "Enable scheduled etcd backups to S3-compatible storage."
  type        = bool
  default     = false

  validation {
    condition = !var.etcd_backup_enabled || alltrue([
      try(trimspace(var.etcd_backup_s3_endpoint) != "", false),
      try(trimspace(var.etcd_backup_s3_bucket) != "", false),
      try(trimspace(var.etcd_backup_s3_access_key) != "", false),
      try(trimspace(var.etcd_backup_s3_secret_key) != "", false)
    ])
    error_message = "etcd backup requires an S3 endpoint, bucket, access key and secret key."
  }
}

variable "etcd_backup_schedule" {
  description = "Cron schedule for etcd backups in UTC."
  type        = string
  default     = "0 1 * * *"
}

variable "etcd_backup_s3_endpoint" {
  description = "S3-compatible storage API endpoint."
  type        = string
  default     = null
}

variable "etcd_backup_s3_bucket" {
  description = "S3 bucket for etcd backups."
  type        = string
  default     = null
}

variable "etcd_backup_s3_region" {
  description = "S3 region for etcd backups."
  type        = string
  default     = "us-east-1"
}

variable "etcd_backup_s3_access_key" {
  description = "S3 access key for etcd backups."
  type        = string
  default     = null
  sensitive   = true
}

variable "etcd_backup_s3_secret_key" {
  description = "S3 secret key for etcd backups."
  type        = string
  default     = null
  sensitive   = true
}
