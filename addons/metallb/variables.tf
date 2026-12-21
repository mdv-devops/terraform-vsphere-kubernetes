variable "metallb_enabled" {
  description = "Enable metallb"
  type        = bool
  default     = false
}

variable "metallb_helm_version" {
  description = "metallb Helm chart version"
  type        = string
  default     = "0.16.2"
}

variable "metallb_helm_values" {
  description = "Additional metallb Helm values"
  type        = any
  default     = {}
}

variable "name" {
  description = "metallb Helm release name"
  type        = string
  default     = "metallb"
}

variable "namespace" {
  description = "metallb namespace"
  type        = string
  default     = "metallb-system"
}

variable "repository" {
  description = "metallb Helm chart repository"
  type        = string
  default     = "https://metallb.github.io/metallb"
}

variable "chart" {
  description = "metallb Helm chart name"
  type        = string
  default     = "metallb"
}

variable "kubernetes_version" {
  description = "Target Kubernetes version used for Helm chart rendering."
  type        = string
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
    error_message = "L2 advertisements must reference pools defined in metallb_ip_address_pools."
  }
}

variable "prometheus_enabled" {
  description = "Enable Prometheus monitoring for MetalLB."
  type        = bool
  default     = false
}

variable "prometheus_namespace" {
  description = "Namespace of the Prometheus instance."
  type        = string
  default     = ""
}

variable "prometheus_service_account" {
  description = "Service account used by Prometheus to scrape MetalLB metrics."
  type        = string
  default     = ""
}
