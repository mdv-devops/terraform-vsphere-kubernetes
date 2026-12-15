**English** | [Русский](README.ru.md)

# cert-manager

[Module](../../README.md) · [HA cluster](../../examples/ha-cluster/README.md)

## Overview

Manages certificates using controller, webhook and cainjector Deployments in the `cert-manager` namespace. CRDs are installed automatically; the Helm startup API check is disabled.

Helm manifests are applied through Talos inline manifests. Preferred pod anti-affinity does not guarantee separate-node placement.

## Requirements

See [module requirements](../../README.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Access to the chart repository is required. The target Kubernetes version is passed to chart rendering; check compatibility with the selected chart.

OCI chart repository: `oci://quay.io/jetstack/charts`.

## Configuration

| Variable | Default | Description |
|---|---|---|
| `cert_manager_enabled` | `false` | Enable addon |
| `cert_manager_helm_version` | `"v1.21.3"` | Chart version |
| `cert_manager_replicas` | `2` | Replicas per component |
| `cert_manager_helm_values` | `{}` | Additional Helm values |

Root module inputs; see [variables.tf](../../variables.tf).

## Installation

In `terraform.tfvars`:

```hcl
cert_manager_enabled = true
cert_manager_helm_version = "v1.21.3"
cert_manager_replicas = 2
```

```bash
terraform plan
terraform apply
```

## Custom Helm Values

`cert_manager_helm_values` can override replica counts and affinity. Namespace, `crds.enabled=true`, `crds.keep=true` and `startupapicheck.enabled=false` are enforced.

```hcl
cert_manager_helm_values = {
  resources = {
    requests = { cpu = "100m", memory = "128Mi" }
    limits   = { cpu = "500m", memory = "256Mi" }
  }
}
```

## Monitoring

The module controls `prometheus.enabled` and `prometheus.servicemonitor.enabled` through `prometheus_enabled`. Both are enabled when Prometheus is enabled and disabled otherwise.

See [Prometheus](../prometheus/README.md).

With Prometheus enabled, verify ServiceMonitor resources and the corresponding targets in Prometheus:

```bash
kubectl -n cert-manager get servicemonitor
```

## Verification

```bash
kubectl -n cert-manager get deployments,pods -o wide
kubectl get crd -o name | grep cert-manager.io
```

Save the following test as `test-cm.yaml`:

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: cert-manager-test
---
apiVersion: cert-manager.io/v1
kind: Issuer
metadata:
  name: selfsigned-issuer
  namespace: cert-manager-test
spec:
  selfSigned: {}
---
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: test-certificate
  namespace: cert-manager-test
spec:
  secretName: test-tls
  dnsNames:
    - test.example.com
  issuerRef:
    name: selfsigned-issuer
    kind: Issuer
    group: cert-manager.io
```

```bash
kubectl apply -f test-cm.yaml
kubectl -n cert-manager-test wait --for=condition=Ready certificate/test-certificate --timeout=120s
kubectl -n cert-manager-test get issuer,certificate,certificaterequest,secret
kubectl delete namespace cert-manager-test
```

## Upgrade

Check compatibility and release notes, change `cert_manager_helm_version`, review the plan and apply. Repeat the verification above.

```bash
terraform plan
terraform apply
```

## Uninstallation

**Warning:** disabling removes cert-manager CRDs and associated custom resources across namespaces despite `crds.keep=true`. Back up resources and required TLS Secrets first; assess dependent workloads.

```hcl
cert_manager_enabled = false
```

```bash
terraform plan
terraform apply
```
