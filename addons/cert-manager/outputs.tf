output "config_patches" {
  description = "Talos KubeInlineManifestConfig patches for cert-manager"

  value = var.cert_manager_enabled ? [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeInlineManifestConfig"
      name       = var.name
      manifest = join("\n---\n", [
        yamlencode({
          apiVersion = "v1"
          kind       = "Namespace"
          metadata = {
            name = var.namespace
          }
        }),
        data.helm_template.this[0].manifest
      ])
    })
  ] : []
  sensitive = true
}
