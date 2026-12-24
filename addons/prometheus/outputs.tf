output "config_patches" {
  description = "Talos configuration patches for Prometheus prerequisites"
  sensitive   = true

  value = var.prometheus_enabled ? [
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

        yamlencode({
          apiVersion = "v1"
          kind       = "Secret"
          type       = "Opaque"

          metadata = {
            name      = "prometheus-etcd-client"
            namespace = var.namespace
          }

          data = {
            "ca.crt"  = base64encode(var.etcd_ca_cert)
            "tls.crt" = base64encode(tls_locally_signed_cert.etcd_client[0].cert_pem)
            "tls.key" = base64encode(tls_private_key.etcd_client[0].private_key_pem)
          }
        })
      ])
    })
  ] : []
}

output "control_plane_config_patches" {
  description = "Talos control plane configuration patches for Prometheus monitoring"

  value = var.prometheus_enabled ? [
    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeControllerManagerConfig"

      extraArgs = {
        "bind-address" = "0.0.0.0"
      }
    }),

    yamlencode({
      apiVersion = "v1alpha1"
      kind       = "KubeSchedulerConfig"

      extraArgs = {
        "bind-address" = "0.0.0.0"
      }
    })
  ] : []
}

output "namespace" {
  description = "Prometheus namespace"
  value       = var.namespace
}

output "release_name" {
  description = "Prometheus Helm release name"
  value       = var.name
}

output "service_account_name" {
  description = "Service account name used by the Prometheus instance"

  value = var.prometheus_enabled ? one([
    for manifest in values(data.helm_template.this[0].manifests) :
    yamldecode(manifest).spec.serviceAccountName
    if try(yamldecode(manifest).kind == "Prometheus", false)
  ]) : ""
}

output "helm_values" {
  description = "Rendered Helm values for kube-prometheus-stack"
  value       = local.helm_values
  sensitive   = true
}

output "repository" {
  description = "Prometheus Helm chart repository"
  value       = var.repository
}

output "chart" {
  description = "Prometheus Helm chart name"
  value       = var.chart
}
