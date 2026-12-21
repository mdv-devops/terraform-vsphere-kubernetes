variable "cert_manager_enabled" {
  description = "Enable cert-manager."
  type        = bool
  default     = false
}

variable "cert_manager_helm_version" {
  description = "cert-manager Helm chart version."
  type        = string
  default     = "v1.21.3"
}

variable "cert_manager_helm_values" {
  description = "Additional cert-manager Helm values."
  type        = any
  default     = {}
}

variable "cert_manager_replicas" {
  description = "Number of replicas for each cert-manager component."
  type        = number
  default     = 2

  validation {
    condition     = var.cert_manager_replicas >= 1 && floor(var.cert_manager_replicas) == var.cert_manager_replicas
    error_message = "cert-manager replicas must be a positive integer."
  }
}

variable "name" {
  description = "cert-manager Helm release name."
  type        = string
  default     = "cert-manager"
}

variable "namespace" {
  description = "cert-manager namespace."
  type        = string
  default     = "cert-manager"
}

variable "repository" {
  description = "cert-manager Helm chart repository."
  type        = string
  default     = "oci://quay.io/jetstack/charts"
}

variable "chart" {
  description = "cert-manager Helm chart name."
  type        = string
  default     = "cert-manager"
}

variable "kubernetes_version" {
  description = "Target Kubernetes version used for Helm chart rendering."
  type        = string
}

variable "prometheus_enabled" {
  description = "Enable Prometheus metrics and ServiceMonitor for cert-manager."
  type        = bool
  default     = false
}
