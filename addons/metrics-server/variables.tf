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
    error_message = "Replicas must be at least 1."
  }
}

variable "name" {
  description = "The name of Metrics Server helm release"
  type        = string
  default     = "metrics-server"
}

variable "namespace" {
  description = "Metrics Server Helm resease namespace"
  type        = string
  default     = "kube-system"
}

variable "repository" {
  description = "Metrics Server Helm chart repo"
  type        = string
  default     = "https://kubernetes-sigs.github.io/metrics-server/"
}

variable "chart" {
  description = "Metrics Server Helm chart name"
  type        = string
  default     = "metrics-server"
}

variable "metrics_server_kubelet_insecure_tls" {
  description = "Disable kubelet serving certificate verification"
  type        = bool
  default     = true
}
variable "metrics_server_helm_values" {
  description = "Additional Metrics Server Helm values"
  type        = any
  default = {
    affinity = {
      podAntiAffinity = {
        preferredDuringSchedulingIgnoredDuringExecution = [
          {
            weight = 100
            podAffinityTerm = {
              labelSelector = {
                matchLabels = {
                  "app.kubernetes.io/name" = "metrics-server"
                }
              }
              topologyKey = "kubernetes.io/hostname"
            }
          }
        ]
      }
    }
  }
}

variable "prometheus_enabled" {
  description = "Enable Prometheus ServiceMonitor for Metrics Server."
  type        = bool
  default     = false
}
