locals {
  # The chart accepts extraManifests as either a list or a map.
  user_extra_manifests = try([for manifest in var.prometheus_helm_values.extraManifests : manifest], [])

  helm_values = [
    yamlencode({
      grafana = {
        enabled = false
      }

      prometheus = {
        prometheusSpec = {
          serviceMonitorSelectorNilUsesHelmValues = false
          serviceMonitorSelector                  = {}
          serviceMonitorNamespaceSelector         = {}

          podMonitorSelectorNilUsesHelmValues = false
          podMonitorSelector                  = {}
          podMonitorNamespaceSelector         = {}

          ruleSelectorNilUsesHelmValues = false
          ruleSelector                  = {}
          ruleNamespaceSelector         = {}

          scrapeConfigSelectorNilUsesHelmValues = false
          scrapeConfigSelector                  = {}
          scrapeConfigNamespaceSelector         = {}
        }
      }
    }),

    yamlencode(var.prometheus_helm_values),

    yamlencode({
      crds = {
        enabled = false

        upgradeJob = {
          enabled = false
        }
      }

      prometheusOperator = {
        tls = {
          enabled = true
        }

        admissionWebhooks = {
          enabled       = true
          failurePolicy = ""

          patch = {
            enabled = true
          }

          certManager = {
            enabled = false
          }
        }
      }

      kubeEtcd = {
        endpoints = var.control_plane_ips

        service = {
          port       = 2383
          targetPort = 2383
        }

        serviceMonitor = {
          scheme        = "https"
          authorization = null

          tlsConfig = {
            insecureSkipVerify = false

            ca = {
              secret = {
                name = "prometheus-etcd-client"
                key  = "ca.crt"
              }
            }

            cert = {
              secret = {
                name = "prometheus-etcd-client"
                key  = "tls.crt"
              }
            }

            keySecret = {
              name = "prometheus-etcd-client"
              key  = "tls.key"
            }
          }
        }
      }

      prometheus = {
        prometheusSpec = {
          externalLabels = {
            cluster = var.cluster_name
          }
        }
      }

      kubeProxy = {
        enabled = var.kube_proxy_enabled
      }

      defaultRules = {
        rules = {
          kubeProxy = var.kube_proxy_enabled
        }
      }

      extraManifests = concat(local.user_extra_manifests, [
        <<-YAML
          {{- $webhooks := .Values.prometheusOperator.admissionWebhooks }}
          {{- $patch := $webhooks.patch }}
          {{- if and .Values.prometheusOperator.enabled $webhooks.enabled $patch.enabled (not $webhooks.certManager.enabled) }}
          {{- $registry := .Values.global.imageRegistry | default $patch.image.registry }}
          apiVersion: batch/v1
          kind: Job
          metadata:
            name: {{ include "kube-prometheus-stack.fullname" . }}-admission-fail-policy
            namespace: {{ include "kube-prometheus-stack.namespace" . }}
            annotations:
              helm.sh/hook: post-install,post-upgrade
              helm.sh/hook-weight: "10"
              helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded,hook-failed
          spec:
            ttlSecondsAfterFinished: {{ $patch.ttlSecondsAfterFinished }}
            backoffLimit: 3
            template:
              {{- with $patch.podAnnotations }}
              metadata:
                annotations:
                  {{- toYaml . | nindent 8 }}
              {{- end }}
              spec:
                restartPolicy: OnFailure
                serviceAccountName: {{ include "kube-prometheus-stack.fullname" . }}-admission
                {{- with $patch.priorityClassName }}
                priorityClassName: {{ . | quote }}
                {{- end }}
                {{- if .Values.global.imagePullSecrets }}
                imagePullSecrets:
                  {{- include "kube-prometheus-stack.imagePullSecrets" . | trim | nindent 8 }}
                {{- end }}
                {{- with $patch.securityContext }}
                securityContext:
                  {{- toYaml . | nindent 8 }}
                {{- end }}
                {{- with $patch.nodeSelector }}
                nodeSelector:
                  {{- toYaml . | nindent 8 }}
                {{- end }}
                {{- with $patch.affinity }}
                affinity:
                  {{- toYaml . | nindent 8 }}
                {{- end }}
                {{- with $patch.tolerations }}
                tolerations:
                  {{- toYaml . | nindent 8 }}
                {{- end }}
                containers:
                  - name: patch
                    image: {{ printf "%s/%s:%s" $registry $patch.image.repository $patch.image.tag }}{{ with $patch.image.sha }}@sha256:{{ . }}{{ end }}
                    imagePullPolicy: {{ $patch.image.pullPolicy }}
                    args:
                      - patch
                      - --webhook-name={{ include "kube-prometheus-stack.fullname" . }}-admission
                      - --namespace={{ include "kube-prometheus-stack.namespace" . }}
                      - --secret-name={{ include "kube-prometheus-stack.fullname" . }}-admission
                      - --patch-failure-policy=Fail
                    {{- with $webhooks.patchWebhookJob.securityContext }}
                    securityContext:
                      {{- toYaml . | nindent 12 }}
                    {{- end }}
                    resources:
                      {{- toYaml $patch.resources | nindent 12 }}
          {{- end }}
        YAML
      ])

    })
  ]
}

data "helm_template" "this" {
  count = var.prometheus_enabled ? 1 : 0

  name         = var.name
  namespace    = var.namespace
  repository   = var.repository
  chart        = var.chart
  version      = var.prometheus_helm_version
  kube_version = trimprefix(var.kubernetes_version, "v")

  include_crds = false

  values = local.helm_values
}
