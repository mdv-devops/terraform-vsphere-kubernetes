**English** | [Русский](README.ru.md)

# terraform-vsphere-kubernetes

Terraform module for deploying and managing Talos Linux Kubernetes clusters on VMware vSphere.

## Table of contents

- [Features](#features)
- [Requirements](#requirements)
- [Quick start](#quick-start)
- [Examples](#examples)
- [Addons](#addons)
- [Configuration](#configuration)
- [Cluster management](#cluster-management)
- [Security](#security)

## Features

- Automated Talos Linux VM provisioning and Kubernetes bootstrap.
- Single and highly available control-plane configurations.
- Control-plane and worker nodepool scaling with guarded node decommissioning.
- Automated Talos OS and Kubernetes upgrades.
- Guarded full cluster destruction.
- Static networking, Kubernetes API VIP and configurable primary-interface IPv6.
- Configurable VM resources, CPU Hot Add and Memory Hot Add.
- Flannel or Cilium CNI with protection against changes after deployment.
- Gateway API CRDs, integrated addons and initial Deployment rebalance.
- Generated kubeconfig and talosconfig outputs.

## Requirements

- Terraform >= 1.16.0.
- VMware vSphere with an existing Talos VM template, datacenter, datastore, network, resource pool and VM folder.
- Bash, `talosctl`, `kubectl`, `jq` and GNU-compatible command-line utilities (including `timeout`, `base64`, `tee`, `paste` and `sort`).
- Network access to vCenter, Talos nodes and the Kubernetes API.

See [versions.tf](versions.tf) for provider requirements.

## Quick start

```bash
cd examples/ha-cluster
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` for your environment, remove the example `vsphere_password` assignment, and provide the password securely:

```bash
export TF_VAR_vsphere_password="YOUR_PASSWORD"
terraform init
terraform validate
terraform plan
terraform apply
```

The module defaults to Flannel. The HA example includes Cilium settings; remove or comment out the CNI section before initial deployment to use Flannel. Changing the CNI of an existing cluster is not supported.

Export cluster credentials:

```bash
umask 077
terraform output -raw kubeconfig > kubeconfig
terraform output -raw talosconfig > talosconfig
kubectl --kubeconfig kubeconfig get nodes
```

See the [deployment guide](examples/ha-cluster/README.md#deployment) for details.

## Examples

| Example | Description |
|---|---|
| [HA cluster](examples/ha-cluster/) | Multiple control-plane and worker nodes with an API VIP |
| [Single control-plane](examples/single-control-plane/) | Basic cluster configuration |

## Addons

| Addon | Module default |
|---|---|
| [Talos CCM](addons/talos-ccm/README.md) | `false` |
| [Metrics Server](addons/metrics-server/README.md) | `true` |
| [cert-manager](addons/cert-manager/README.md) | `false` |
| [MetalLB](addons/metallb/README.md) | `false` |
| [Cilium](addons/cilium/README.md) | When `cni = "cilium"` |
| [Gateway API](addons/gateway-api/README.md) | Always |
| [Prometheus](addons/prometheus/README.md) | `false` |

Most addons are managed through Talos manifests. Prometheus is installed as a separate Terraform Helm release after prerequisite reconciliation. Prometheus Operator CRDs are managed separately and enabled by default.

With Cilium selected, the module can bootstrap a Gateway with a dedicated VIP using LB IPAM and L2 Announcements. MetalLB can coexist and handle ordinary LoadBalancer Services without a class. Optional [JSON access logs](addons/cilium/README.md#gateway-access-logs) are enabled through `cilium_gateway_access_logs_enabled` (default `false`). See [Cilium Gateway API](addons/cilium/README.md#gateway-api).

## Configuration

- [Nodepools](examples/ha-cluster/README.md#nodepools)
- [Networking](examples/ha-cluster/README.md#networking)
- [Kubernetes addons](examples/ha-cluster/README.md#kubernetes-addons)
- [Lifecycle configuration](examples/ha-cluster/README.md#lifecycle-configuration)

See [variables.tf](variables.tf) for all module inputs and [outputs.tf](outputs.tf) for outputs.

## Cluster management

- [Cluster scaling](examples/ha-cluster/README.md#cluster-scaling)
- [Talos OS upgrades](examples/ha-cluster/README.md#talos-os-upgrades)
- [Kubernetes upgrades](examples/ha-cluster/README.md#kubernetes-upgrades)
- [Full cluster destruction](examples/ha-cluster/README.md#full-cluster-destruction)

Review every Terraform plan before applying changes. Full cluster destruction requires explicitly disabling the destruction guard and applying that change before running destroy.

## Security

- Protect Terraform state, saved plans, generated credentials and vSphere VM configuration properties.
- Use a secured state backend and provide credentials through environment variables or a secrets manager.
- Never commit local variable files, state, plans, kubeconfig, talosconfig or lifecycle artifacts.
- Use verified vCenter TLS certificates in production.

Sensitive Terraform values are not encrypted merely by being marked sensitive.
