variable "enabled" {
  description = "Enable kube-prometheus-stack"
  type        = bool
  default     = false
}

variable "helm_version" {
  description = "Version of the kube-prometheus-stack Helm chart"
  type        = string
  default     = "94.6.0"
}

variable "helm_values" {
  description = "Additional Helm values for kube-prometheus-stack"
  type        = any
  default     = {}
}

variable "name" {
  description = "Helm release name"
  type        = string
  default     = "prometheus"
}

variable "namespace" {
  description = "Namespace for kube-prometheus-stack"
  type        = string
  default     = "monitoring"
}

variable "repository" {
  description = "Helm chart repository"
  type        = string
  default     = "https://prometheus-community.github.io/helm-charts"
}

variable "chart" {
  description = "Helm chart name"
  type        = string
  default     = "kube-prometheus-stack"
}

variable "kubernetes_version" {
  description = "Target Kubernetes version"
  type        = string
}

variable "cluster_name" {
  description = "Kubernetes cluster name used as a Prometheus external label."
  type        = string
}

variable "cert_manager_enabled" {
  description = "Enable cert-manager integration for admission webhooks"
  type        = bool
  default     = false
}

variable "kube_proxy_enabled" {
  description = "Enable kube-proxy monitoring"
  type        = bool
  default     = true
}

variable "control_plane_ips" {
  description = "Control plane IP addresses for etcd monitoring"
  type        = list(string)
}

variable "etcd_ca_cert" {
  description = "PEM-encoded etcd CA certificate."
  type        = string
  sensitive   = true
}

variable "etcd_ca_key" {
  description = "PEM-encoded etcd CA private key."
  type        = string
  sensitive   = true
}
