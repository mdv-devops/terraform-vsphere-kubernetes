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
  description = "Set this value if using Windows Git Bash"
  type        = string
  default     = ""
}
variable "vsphere_datacenter" {
  type    = string
  default = ""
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
    name                   = string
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
    name                   = string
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
variable "ntp_servers" {
  type = list(string)
  default = [
    ""
  ]
}
variable "bootstrap_node_name" {
  type    = string
  default = ""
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
