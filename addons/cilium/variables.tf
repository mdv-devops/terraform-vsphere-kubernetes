variable "enabled" {
  description = "Enable Cilium CNI."
  type        = bool
  default     = false
}

variable "helm_version" {
  description = "Cilium Helm chart version."
  type        = string
  default     = "1.20.5"
}

variable "helm_values" {
  description = "Additional Cilium Helm values."
  type        = any
  default     = {}
}

variable "name" {
  description = "Cilium Helm release name."
  type        = string
  default     = "cilium"
}

variable "namespace" {
  description = "Cilium namespace."
  type        = string
  default     = "kube-system"
}

variable "repository" {
  description = "Cilium Helm chart repository."
  type        = string
  default     = "oci://quay.io/cilium/charts"
}

variable "chart" {
  description = "Cilium Helm chart name."
  type        = string
  default     = "cilium"
}

variable "kubernetes_version" {
  description = "Target Kubernetes version used for Helm chart rendering."
  type        = string
}

variable "operator_replicas" {
  description = "Number of Cilium operator replicas."
  type        = number
  default     = 2

  validation {
    condition     = var.operator_replicas >= 1 && floor(var.operator_replicas) == var.operator_replicas
    error_message = "Cilium operator replicas must be a positive integer."
  }
}

variable "kube_proxy_replacement" {
  description = "Enable Cilium kube-proxy replacement."
  type        = bool
  default     = true
}

variable "hubble_enabled" {
  description = "Enable Hubble and Hubble Relay."
  type        = bool
  default     = true
}

variable "hubble_ui_enabled" {
  description = "Enable Hubble UI."
  type        = bool
  default     = true

  validation {
    condition     = !var.hubble_ui_enabled || var.hubble_enabled
    error_message = "Hubble UI requires Hubble to be enabled."
  }
}

variable "gateway_api_enabled" {
  description = "Enable Cilium Gateway API support."
  type        = bool
  default     = true

  validation {
    condition     = !var.gateway_api_enabled || var.kube_proxy_replacement
    error_message = "Cilium Gateway API requires kube-proxy replacement."
  }
}

variable "prometheus_enabled" {
  description = "Enable Prometheus ServiceMonitors for Cilium components."
  type        = bool
  default     = false
}
