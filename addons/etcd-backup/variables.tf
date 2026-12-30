variable "etcd_backup_enabled" {
  description = "Enable scheduled etcd backups to S3-compatible storage"
  type        = bool
  default     = false
}

variable "etcd_backup_schedule" {
  description = "Cron schedule for etcd backups in UTC"
  type        = string
  default     = "0 1 * * *"
}

variable "etcd_backup_s3_endpoint" {
  description = "S3-compatible storage API endpoint"
  type        = string
  default     = null
}

variable "etcd_backup_s3_bucket" {
  description = "S3 bucket for etcd backups"
  type        = string
  default     = null
}

variable "etcd_backup_s3_region" {
  description = "S3 region for etcd backups"
  type        = string
  default     = "us-east-1"
}

variable "etcd_backup_s3_access_key" {
  description = "S3 access key for etcd backups"
  type        = string
  default     = null
  sensitive   = true
}

variable "etcd_backup_s3_secret_key" {
  description = "S3 secret key for etcd backups"
  type        = string
  default     = null
  sensitive   = true
}

variable "cluster_name" {
  description = "Cluster name used as the S3 object prefix"
  type        = string
}

variable "talos_version" {
  description = "Talos version used for the talosctl container image"
  type        = string
}

variable "endpoint" {
  description = "Talos API endpoint used for etcd snapshots"
  type        = string
}
