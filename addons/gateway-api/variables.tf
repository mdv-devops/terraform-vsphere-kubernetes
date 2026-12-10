variable "gateway_api_version" {
  description = "Gateway API CRDs version."
  type        = string
  default     = "v1.6.3"

  validation {
    condition     = can(regex("^v[0-9]+\\.[0-9]+\\.[0-9]+$", var.gateway_api_version))
    error_message = "Gateway API version must use the vX.Y.Z format."
  }
}
