module "etcd_backup" {
  source = "./addons/etcd-backup"

  etcd_backup_enabled       = var.etcd_backup_enabled
  etcd_backup_schedule      = var.etcd_backup_schedule
  etcd_backup_s3_endpoint   = var.etcd_backup_s3_endpoint
  etcd_backup_s3_bucket     = var.etcd_backup_s3_bucket
  etcd_backup_s3_region     = var.etcd_backup_s3_region
  etcd_backup_s3_access_key = var.etcd_backup_s3_access_key
  etcd_backup_s3_secret_key = var.etcd_backup_s3_secret_key

  cluster_name  = var.cluster_name
  talos_version = var.talos_version
  endpoint      = coalesce(var.control_plane_vip, local.bootstrap_node)
}
