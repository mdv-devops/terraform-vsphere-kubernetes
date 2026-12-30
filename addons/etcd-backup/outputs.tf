output "config_patches" {
  description = "Talos KubeInlineManifestConfig patches for etcd backup"

  value = var.etcd_backup_enabled ? [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeInlineManifestConfig"
      name       = local.name
      manifest   = local.manifest
    })
  ] : []

  sensitive = true
}
