output "config_patches" {
  description = "Talos KubeInlineManifestConfig patches for Cilium."

  value = var.cilium_enabled ? concat(
    [
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeInlineManifestConfig"
        name       = var.name
        manifest   = data.helm_template.this[0].manifest
      })
    ],
    local.gateway_lb_enabled ? [
      yamlencode({
        apiVersion = "v1alpha1"
        kind       = "KubeInlineManifestConfig"
        name       = "${var.name}-configuration"
        manifest   = join("\n---\n", local.configuration_manifests)
      })
    ] : []
  ) : []

  sensitive = true
}
