**English** | [Русский](README.ru.md)

# Metrics Server

[Module](../../README.md) · [HA cluster](../../examples/ha-cluster/README.md)

## Overview

Provides resource metrics for `kubectl top` and resource-based autoscaling in `kube-system`. Without Talos CCM, kubelet certificate verification is disabled via `--kubelet-insecure-tls`; enabling CCM enables verification.

Helm manifests are applied through Talos inline manifests. Preferred pod anti-affinity does not guarantee separate-node placement.

## Requirements

See [module requirements](../../README.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Access to the chart repository is required.

## Configuration

| Variable | Default | Description |
|---|---|---|
| `metrics_server_enabled` | `true` | Enable addon |
| `metrics_server_helm_version` | `"3.14.0"` | Chart version |
| `metrics_server_replicas` | `2` | Replicas |

Root module inputs; see [variables.tf](../../variables.tf).

## Installation

In `terraform.tfvars`:

```hcl
metrics_server_enabled = true
metrics_server_helm_version = "3.14.0"
metrics_server_replicas = 2
```

```bash
terraform plan
terraform apply
```

## Custom Helm Values

The root module does not expose custom Helm values. The child module accepts `helm_values`; its final `args` value is controlled by `kubelet_insecure_tls`.

## Monitoring

When `prometheus_enabled = true`, the module enables the Metrics Server monitoring endpoint and ServiceMonitor. Prometheus monitoring is separate from the resource metrics API used by `kubectl top` and HPA.

See [Prometheus](../prometheus/README.md).

With Prometheus enabled, verify ServiceMonitor resources and the corresponding targets in Prometheus:

```bash
kubectl -n kube-system get servicemonitor
```

## Verification

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=metrics-server -o wide
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
kubectl top pods -A
```

## Upgrade

Check compatibility and release notes, change `metrics_server_helm_version`, review the plan and apply. Repeat the verification above.

```bash
terraform plan
terraform apply
```

## Uninstallation

Disabling removes the inline manifest; check for remaining resources and clean up explicitly if necessary. `kubectl top` and consumers of resource metrics may stop working.

```hcl
metrics_server_enabled = false
```

```bash
terraform plan
terraform apply
```
