variable "cilium_enabled" {
  description = "Enable Cilium CNI."
  type        = bool
  default     = false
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
  default     = false

  validation {
    condition     = !var.cilium_gateway_api_enabled || var.cilium_kube_proxy_replacement
    error_message = "Cilium Gateway API requires kube-proxy replacement."
  }
}

variable "prometheus_enabled" {
  description = "Enable Prometheus ServiceMonitors for Cilium components."
  type        = bool
  default     = false
}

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
