**English** | [Русский](README.ru.md)

# Talos CCM

[Module](../../README.md) · [HA cluster](../../examples/ha-cluster/README.md)

## Overview

Approves kubelet serving CSRs using `node-csr-approval`; `cloud-node` is disabled. Enables kubelet `serverTLSBootstrap` and schedules CCM on control-plane nodes in `kube-system`.

Helm manifests are applied through Talos inline manifests. Preferred pod anti-affinity does not guarantee separate-node placement.

## Requirements

See [module requirements](../../README.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Access to the chart repository is required.

## Configuration

| Variable | Default | Description |
|---|---|---|
| `talos_ccm_enabled` | `false` | Enable addon |
| `talos_ccm_helm_version` | `"0.5.8"` | Chart version |
| `talos_ccm_replicas` | `2` | Replicas |

Root module inputs; see [variables.tf](../../variables.tf). The HA example enables CCM.

## Installation

In `terraform.tfvars`:

```hcl
talos_ccm_enabled = true
talos_ccm_helm_version = "0.5.8"
talos_ccm_replicas = 2
```

```bash
terraform plan
terraform apply
```

## Custom Helm Values

Custom Helm values are not exposed by this module.

## Verification

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=talos-cloud-controller-manager -o wide
kubectl get csr
kubectl -n kube-system get lease cloud-controller-manager-talos
```

Serving CSRs should be `Approved,Issued`. TLS verification requires OpenSSL. Adjust IPs for your nodes; expect `Verify return code: 0 (ok)`.

```bash
kubectl config view --raw --minify --flatten -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > kubernetes-ca.crt
for ip in 192.168.43.{10..15}; do echo "=== $ip ==="; openssl s_client -connect "$ip:10250" -CAfile kubernetes-ca.crt -verify_ip "$ip" -verify_return_error </dev/null 2>&1 | grep -Ei 'verification|verify return code|verify error'; done
```

After scale-out, check new nodes’ CSRs, certificates and metrics.

## Upgrade

Check compatibility and release notes, change `talos_ccm_helm_version`, review the plan and apply. Repeat the verification above.

```bash
terraform plan
terraform apply
```

## Uninstallation

Disabling removes the inline manifest; check for remaining resources and clean up explicitly if necessary. Automatic serving CSR approval stops and Metrics Server switches to insecure kubelet TLS mode.

```hcl
talos_ccm_enabled = false
```

```bash
terraform plan
terraform apply
```
