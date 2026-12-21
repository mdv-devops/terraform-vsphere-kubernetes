output "config_patches" {
  description = "Talos KubeInlineManifestConfig patches for metallb"

  value = var.metallb_enabled ? concat([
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
            labels = {
              "pod-security.kubernetes.io/enforce" = "privileged"
              "pod-security.kubernetes.io/audit"   = "privileged"
              "pod-security.kubernetes.io/warn"    = "privileged"
            }
          }
        }),
        local.helm_manifest
      ])
    })
    ], length(concat(local.pool_manifests, local.advertisement_manifests)) > 0 ? [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeInlineManifestConfig"
      name       = "${var.name}-configuration"
      manifest   = join("\n---\n", concat(local.pool_manifests, local.advertisement_manifests))
    })
  ] : []) : []

  sensitive = true
}
