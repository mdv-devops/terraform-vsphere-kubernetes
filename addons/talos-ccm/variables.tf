variable "enabled" {
  description = "Enable Talos Cloud Controller Manager"
  type        = bool
  default     = false
}

variable "helm_version" {
  description = "Talos CCM Helm chart version"
  type        = string
  default     = "0.5.8"
}

variable "replicas" {
  description = "Number of Talos CCM replicas"
  type        = number
  default     = 2

  validation {
    condition     = var.replicas >= 1 && floor(var.replicas) == var.replicas
    error_message = "Replicas must be a positive integer."
  }
}

variable "name" {
  description = "Talos CCM Helm release name"
  type        = string
  default     = "talos-ccm"
}

variable "namespace" {
  description = "Talos CCM namespace"
  type        = string
  default     = "kube-system"
}

variable "repository" {
  description = "Talos CCM Helm chart repository"
  type        = string
  default     = "oci://ghcr.io/siderolabs/charts"
}

variable "chart" {
  description = "Talos CCM Helm chart name"
  type        = string
  default     = "talos-cloud-controller-manager"
}
