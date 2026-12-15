**English** | [Русский](README.ru.md)

# MetalLB

[Module](../../README.md) · [HA cluster](../../examples/ha-cluster/README.md)

## Overview

Provides external IP addresses for Kubernetes LoadBalancer Services. The controller and speaker run in `metallb-system`. Native Layer 2 mode is configured by default; FRR-K8s is disabled. CRDs are installed automatically. The MetalLB namespace uses privileged Pod Security settings for the speaker. Helm manifests and optional address configuration are managed through Talos inline manifests.

## Requirements

See [module requirements](../../README.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Chart repository access and compatible Kubernetes version are required. Reserve unused addresses outside DHCP, node addresses and the API VIP. The network must permit L2 announcements.

## Configuration

| Variable | Default | Description |
|---|---|---|
| `metallb_enabled` | `false` | Enable addon |
| `metallb_helm_version` | `"0.16.2"` | Chart version |
| `metallb_helm_values` | `{}` | Additional Helm values |
| `metallb_ip_address_pools` | `{}` | Named IP address pools |
| `metallb_l2_advertisements` | `{}` | Named L2 advertisements |

Root module inputs; see [variables.tf](../../variables.tf). Pool entries require `addresses` (CIDR or IP ranges); `auto_assign` defaults to `true`, `avoid_buggy_ips` to `false`. Advertisements accept `ip_address_pools`, `interfaces` and `node_selectors` (Kubernetes label selectors with `matchLabels` and `matchExpressions`). All three default to empty lists. An empty pool list selects all pools; named pools must be defined in the Terraform map. Empty maps do not create configuration resources.

## Installation

In `terraform.tfvars`, adapt the example addresses to your network:

```hcl
metallb_enabled      = true
metallb_helm_version = "0.16.2"
metallb_helm_values  = {}

metallb_ip_address_pools = {
  default-pool = {
    addresses       = ["192.168.43.230-192.168.43.240"]
    auto_assign     = true
    avoid_buggy_ips = false
  }
}

metallb_l2_advertisements = {
  default-l2 = {
    ip_address_pools = ["default-pool"]
  }
}
```

```bash
terraform plan
terraform apply
```

## Custom Helm Values

Use `metallb_helm_values` to override chart defaults, for example container resources. CRD installation is enforced.

```hcl
metallb_helm_values = {
  controller = {
    resources = {
      requests = { cpu = "100m", memory = "128Mi" }
      limits   = { cpu = "500m", memory = "256Mi" }
    }
  }
  speaker = {
    resources = {
      requests = { cpu = "100m", memory = "128Mi" }
      limits   = { cpu = "500m", memory = "256Mi" }
    }
  }
}
```

## Monitoring

When `prometheus_enabled = true`, the module enables ServiceMonitor and configures RBAC for the Prometheus ServiceAccount. PodMonitor, scrape annotations and the chart-provided PrometheusRule are disabled by the module.

See [Prometheus](../prometheus/README.md).

With Prometheus enabled, verify ServiceMonitor resources and the corresponding targets in Prometheus:

```bash
kubectl -n metallb-system get servicemonitor
```

## Verification

```bash
kubectl -n metallb-system get deployment,daemonset,pods -o wide
kubectl -n metallb-system get ipaddresspools,l2advertisements,configurationstates
kubectl get svc -A
```

Check controller and speaker readiness, expected pools and advertisements, and `Valid` configuration states. For an existing LoadBalancer Service, verify the assigned external IP and connectivity.

## Upgrade

Check compatibility and release notes, change `metallb_helm_version`, review the plan and apply. Repeat verification. Uninterrupted service availability is not guaranteed.

```bash
terraform plan
terraform apply
```

## Uninstallation

**Warning:** disabling removes MetalLB manifests, including its CRDs and associated custom resources. LoadBalancer Services can lose their external IPs and connectivity. Back up configuration and assess dependent workloads before disabling.

```hcl
metallb_enabled = false
```

```bash
terraform plan
terraform apply
```
