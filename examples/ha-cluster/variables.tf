variable "vsphere_user" {
  type    = string
  default = ""
}
variable "vsphere_password" {
  type      = string
  default   = ""
  sensitive = true
}
variable "vsphere_server" {
  type    = string
  default = ""
}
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
variable "vsphere_datacenter" {
  type    = string
  default = ""
}
variable "vsphere_compute_cluster" {
  type    = string
  default = null
}
variable "vsphere_datastore" {
  type    = string
  default = ""
}
variable "vsphere_network" {
  type    = string
  default = ""
}
variable "vsphere_resource_pool" {
  type    = string
  default = ""
}
variable "vsphere_folder" {
  type    = string
  default = ""
}
variable "talos_template_name" {
  type    = string
  default = ""
}
variable "cluster_name" {
  type    = string
  default = ""
}
variable "control_plane_vip" {
  type    = string
  default = ""
}
variable "talos_version" {
  type    = string
  default = ""
}
variable "kubernetes_version" {
  type    = string
  default = ""
}
variable "control_plane_nodepools" {
  description = "Control plane node pools configuration."

  type = list(object({
    cpu_hot_add_enabled    = optional(bool, true)
    memory_hot_add_enabled = optional(bool, true)

    nodes = map(object({
      cpu        = number
      memory_mb  = number
      disk_gb    = number
      ip_address = string
      gateway    = string
      dns        = list(string)
    }))
  }))
}

variable "worker_nodepools" {
  description = "Worker node pools configuration."

  type = list(object({
    cpu_hot_add_enabled    = optional(bool, true)
    memory_hot_add_enabled = optional(bool, true)

    nodes = map(object({
      cpu        = number
      memory_mb  = number
      disk_gb    = number
      ip_address = string
      gateway    = string
      dns        = list(string)
    }))
  }))
}
variable "control_plane_anti_affinity" {
  type     = string
  default  = "disabled"
  nullable = false
}

variable "worker_anti_affinity" {
  type     = string
  default  = "disabled"
  nullable = false
}
variable "ntp_servers" {
  type = list(string)
  default = [
    ""
  ]
}
variable "ipv6_enabled" {
  description = "Enable IPv6 networking on Talos nodes."
  type        = bool
  default     = true
}
#============ Delete cluster ============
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
#=============== Talos CCM ===============

variable "talos_ccm_enabled" {
  description = "Enable Talos CCM for kubelet CSR approval"
  type        = bool
  default     = true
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
    condition     = alltrue([for pool in values(var.metallb_ip_address_pools) : length(pool.addresses) > 0])
    error_message = "Each MetalLB pool must contain at least one address or range."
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
  type    = string
  default = "flannel"
}

variable "cilium_helm_version" {
  type    = string
  default = "1.20.5"
}

variable "cilium_helm_values" {
  type    = any
  default = {}
}

variable "cilium_operator_replicas" {
  type    = number
  default = 2
}

variable "cilium_kube_proxy_replacement" {
  type    = bool
  default = true
}

variable "cilium_hubble_enabled" {
  type    = bool
  default = true
}

variable "cilium_hubble_ui_enabled" {
  type    = bool
  default = true
}

variable "cilium_gateway_api_enabled" {
  type    = bool
  default = true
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
}

variable "cilium_gateway_access_logs_enabled" {
  description = "Enable JSON access logs for Cilium Gateway API."
  type        = bool
  default     = false
}

#========== Prometheus ==========

variable "prometheus_enabled" {
  type    = bool
  default = false
}

variable "prometheus_helm_version" {
  type    = string
  default = "94.6.0"
}

variable "prometheus_helm_values" {
  type    = any
  default = {}
}

#========== etcd Backup ==========

variable "etcd_backup_enabled" {
  type    = bool
  default = false
}

variable "etcd_backup_schedule" {
  type    = string
  default = "0 1 * * *"
}

variable "etcd_backup_s3_endpoint" {
  type    = string
  default = null
}

variable "etcd_backup_s3_bucket" {
  type    = string
  default = null
}

variable "etcd_backup_s3_region" {
  type    = string
  default = "us-east-1"
}

variable "etcd_backup_s3_access_key" {
  type      = string
  default   = null
  sensitive = true
}

variable "etcd_backup_s3_secret_key" {
  type      = string
  default   = null
  sensitive = true
}
