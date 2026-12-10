output "config_patches" {
  description = "Talos configuration patches for Gateway API."

  value = [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeInlineManifestConfig"
      name       = "gateway-api"
      manifest   = data.http.this.response_body
    })
  ]
  sensitive = true
}
