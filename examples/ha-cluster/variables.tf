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
