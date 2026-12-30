locals {
  name      = "etcd-backup"
  namespace = "etcd-backup"

  namespace_manifest = {
    apiVersion = "v1"
    kind       = "Namespace"

    metadata = {
      name = local.namespace
      labels = {
        "pod-security.kubernetes.io/enforce" = "restricted"
        "pod-security.kubernetes.io/audit"   = "restricted"
        "pod-security.kubernetes.io/warn"    = "restricted"
      }
    }
  }

  s3_secret_manifest = {
    apiVersion = "v1"
    kind       = "Secret"

    metadata = {
      name      = "${local.name}-s3"
      namespace = local.namespace
    }

    type = "Opaque"

    data = {
      AWS_ACCESS_KEY_ID     = base64encode(coalesce(var.etcd_backup_s3_access_key, "unused"))
      AWS_SECRET_ACCESS_KEY = base64encode(coalesce(var.etcd_backup_s3_secret_key, "unused"))
    }
  }

  service_account_manifest = {
    apiVersion = "talos.dev/v1alpha1"
    kind       = "ServiceAccount"

    metadata = {
      name      = local.name
      namespace = local.namespace
    }

    spec = {
      roles = [
        "os:etcd:backup"
      ]
    }
  }

  cronjob_manifest = {
    apiVersion = "batch/v1"
    kind       = "CronJob"

    metadata = {
      name      = local.name
      namespace = local.namespace
    }

    spec = {
      schedule                   = var.etcd_backup_schedule
      timeZone                   = "Etc/UTC"
      concurrencyPolicy          = "Forbid"
      successfulJobsHistoryLimit = 1
      failedJobsHistoryLimit     = 3

      jobTemplate = {
        spec = {
          backoffLimit          = 2
          activeDeadlineSeconds = 600

          template = {
            spec = {
              restartPolicy                = "Never"
              automountServiceAccountToken = false

              securityContext = {
                runAsNonRoot = true
                runAsUser    = 1000
                runAsGroup   = 1000
                fsGroup      = 1000

                seccompProfile = {
                  type = "RuntimeDefault"
                }
              }

              initContainers = [
                {
                  name  = "snapshot"
                  image = "ghcr.io/siderolabs/talosctl:v${trimprefix(var.talos_version, "v")}"

                  args = [
                    "--talosconfig",
                    "/var/run/secrets/talos.dev/config",
                    "--endpoints",
                    var.endpoint,
                    "--nodes",
                    var.endpoint,
                    "etcd",
                    "snapshot",
                    "/backup/etcd.snapshot"
                  ]

                  securityContext = {
                    allowPrivilegeEscalation = false
                    readOnlyRootFilesystem   = true

                    capabilities = {
                      drop = ["ALL"]
                    }
                  }

                  volumeMounts = [
                    {
                      name      = "talos-secrets"
                      mountPath = "/var/run/secrets/talos.dev"
                      readOnly  = true
                    },
                    {
                      name      = "backup"
                      mountPath = "/backup"
                    }
                  ]
                }
              ]

              containers = [
                {
                  name  = "upload"
                  image = "public.ecr.aws/aws-cli/aws-cli:2.44.8"

                  command = [
                    "/bin/sh",
                    "-ec"
                  ]

                  args = [
                    replace(<<-EOT
                      TIMESTAMP=$(date -u +%Y%m%dT%H%M%SZ)
                      aws --endpoint-url "$S3_ENDPOINT" s3 cp /backup/etcd.snapshot "s3://$${S3_BUCKET}/$${CLUSTER_NAME}/etcd-$${TIMESTAMP}.snapshot" --no-progress
                    EOT
                    , "\r\n", "\n")
                  ]

                  env = [
                    {
                      name  = "AWS_DEFAULT_REGION"
                      value = var.etcd_backup_s3_region
                    },
                    {
                      name  = "AWS_EC2_METADATA_DISABLED"
                      value = "true"
                    },
                    {
                      name  = "S3_ENDPOINT"
                      value = var.etcd_backup_s3_endpoint
                    },
                    {
                      name  = "S3_BUCKET"
                      value = var.etcd_backup_s3_bucket
                    },
                    {
                      name  = "CLUSTER_NAME"
                      value = var.cluster_name
                    },
                    {
                      name  = "HOME"
                      value = "/tmp"
                    },
                    {
                      name = "AWS_ACCESS_KEY_ID"

                      valueFrom = {
                        secretKeyRef = {
                          name = "${local.name}-s3"
                          key  = "AWS_ACCESS_KEY_ID"
                        }
                      }
                    },
                    {
                      name = "AWS_SECRET_ACCESS_KEY"

                      valueFrom = {
                        secretKeyRef = {
                          name = "${local.name}-s3"
                          key  = "AWS_SECRET_ACCESS_KEY"
                        }
                      }
                    }
                  ]

                  securityContext = {
                    allowPrivilegeEscalation = false
                    readOnlyRootFilesystem   = true

                    capabilities = {
                      drop = ["ALL"]
                    }
                  }

                  volumeMounts = [
                    {
                      name      = "backup"
                      mountPath = "/backup"
                      readOnly  = true
                    }
                  ]
                }
              ]

              volumes = [
                {
                  name = "talos-secrets"

                  secret = {
                    secretName = local.name
                  }
                },
                {
                  name     = "backup"
                  emptyDir = {}
                }
              ]
            }
          }
        }
      }
    }
  }

  manifest = var.etcd_backup_enabled ? join("\n---\n", [
    yamlencode(local.namespace_manifest),
    yamlencode(local.s3_secret_manifest),
    yamlencode(local.service_account_manifest),
    yamlencode(local.cronjob_manifest)
  ]) : ""
}
