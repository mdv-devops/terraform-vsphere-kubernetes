data "helm_template" "this" {
  count = var.metallb_enabled ? 1 : 0

  name         = var.name
  namespace    = var.namespace
  repository   = var.repository
  chart        = var.chart
  version      = var.metallb_helm_version
  kube_version = trimprefix(var.kubernetes_version, "v")

  values = [
    yamlencode({
      frrk8s = {
        enabled  = false
        external = false
      }
      speaker = {
        frr = {
          enabled = false
        }
      }
    }),
    yamlencode(var.metallb_helm_values),
    yamlencode({
      crds = {
        enabled = true
      }
      prometheus = {
        scrapeAnnotations = false
        rbacPrometheus    = var.prometheus_enabled

        namespace      = var.prometheus_namespace
        serviceAccount = var.prometheus_service_account

        podMonitor = {
          enabled = false
        }

        serviceMonitor = {
          enabled = var.prometheus_enabled
        }

        prometheusRule = {
          enabled = false
        }
      }

      "frr-k8s" = {
        prometheus = {
          serviceMonitor = {
            enabled = var.prometheus_enabled
          }
        }
      }
    })
  ]
}

locals {
  namespaced_kinds = [
    "Service",
    "ServiceAccount",
    "Deployment",
    "DaemonSet",
    "StatefulSet",
    "ConfigMap",
    "Secret",
    "Role",
    "RoleBinding",
    "Job",
    "CronJob",
    "ServiceMonitor",
    "PodMonitor",
    "PrometheusRule"
  ]

  helm_manifests = var.metallb_enabled ? [
    for manifest in split("\n---\n", data.helm_template.this[0].manifest) :
    manifest
    if trimspace(manifest) != ""
  ] : []

  helm_manifests_normalized = [
    for manifest in local.helm_manifests :
    try(
      contains(local.namespaced_kinds, yamldecode(manifest).kind) &&
      try(yamldecode(manifest).metadata.namespace, null) == null,
      false
      ) ? yamlencode(merge(
        yamldecode(manifest),
        {
          metadata = merge(
            yamldecode(manifest).metadata,
            { namespace = var.namespace }
          )
        }
    )) : manifest
  ]

  helm_manifest = join("\n---\n", local.helm_manifests_normalized)
}
