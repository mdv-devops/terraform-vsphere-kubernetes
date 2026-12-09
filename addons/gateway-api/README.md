**English** | [Русский](README.ru.md)

# Kubernetes Gateway API

[Module](../../README.md) · [HA cluster](../../examples/ha-cluster/README.md)

## Overview

Gateway API CRDs are always installed regardless of the selected CNI. The module uses the official Standard bundle through Talos inline manifests. With Cilium, the built-in controller is enabled by default; with Flannel, install a separate controller if Gateway API traffic routing is needed.

## Requirements

See [module requirements](../../README.md#requirements). Terraform >= 1.16.0, HTTP provider ~> 3.0. GitHub Releases access and compatible Kubernetes and controller versions are required.

## Configuration

| Variable | Default | Description |
|---|---|---|
| `gateway_api_version` | `"v1.6.3"` | Gateway API CRD version |

Use the `vX.Y.Z` version format. There is no separate CRD disable switch. See [Cilium](../cilium/README.md) for Cilium controller settings.

## Installation

CRDs are installed automatically. Set the version if needed:

```hcl
gateway_api_version = "v1.6.3"
```

```bash
terraform plan
terraform apply
```

## Verification

```bash
kubectl get crd -o name | grep gateway.networking.k8s.io
kubectl get validatingadmissionpolicy,validatingadmissionpolicybinding
kubectl get gatewayclass
kubectl get gateway,httproute -A
```

With Flannel and no separate controller, the GatewayClass list may be empty. CRDs alone do not provide traffic routing.

## Upgrade

Check Kubernetes and controller compatibility, review Gateway API release notes and back up custom resources. Change `gateway_api_version`, review the plan and apply. Repeat verification. Do not downgrade without checking CRD stored-version compatibility.

```bash
terraform plan
terraform apply
```
