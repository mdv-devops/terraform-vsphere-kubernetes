output "config_patches" {
  description = "Talos KubeInlineManifestConfig patches for Talos CCM"

  value = var.talos_ccm_enabled ? [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeInlineManifestConfig"
      name       = var.name
      manifest   = data.helm_template.this[0].manifest
    })
  ] : []
}

output "kubelet_config_patches" {
  description = "Kubelet serving certificate bootstrap patches"

  value = var.talos_ccm_enabled ? [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeletConfig"

      config = {
        serverTLSBootstrap = true
      }
    })
  ] : []
  sensitive = true
}
