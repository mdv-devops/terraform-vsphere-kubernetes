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
- Optional node anti-affinity across ESXi hosts using vSphere DRS.
- Flannel or Cilium CNI with protection against changes after deployment.
- Gateway API CRDs, integrated addons and initial Deployment rebalance.
- Scheduled etcd backups to S3-compatible storage.
- Generated kubeconfig and talosconfig outputs.

## Requirements

- Terraform >= 1.16.0.
- VMware vSphere with an existing Talos VM template, datacenter, datastore, network, resource pool and VM folder.
- Network access to vCenter, Talos nodes, the Kubernetes API and the required provider and addon repositories.

Node anti-affinity additionally requires a DRS-enabled vSphere compute cluster and permissions to manage its VM anti-affinity rules.

### Local tools

| Tool | Requirement |
|---|---|
| Bash | Available in PATH (or configured via `bash_interpreter`) |
| `talosctl` | Compatible with the target Talos version |
| `kubectl` | Within one minor version of the Kubernetes API server |
| `jq` | Available in PATH |
| `timeout` | Supports duration arguments such as `5s` |
| `base64` | Supports `-d` |
| `sort` | Supports `-V` |

Standard shell utilities (including `awk`, `sed`, `grep`, `tee`, `paste` and `mktemp`) are also expected to be available. The Helm CLI is not required; the module uses the Terraform Helm provider.

The module automatically checks the seven local dependencies listed above during normal Terraform planning using [preflight.sh](scripts/preflight.sh). Missing dependencies or unsupported command options cause planning to fail with an error message.

### Platform setup

- **Linux:** install Bash, GNU Coreutils, jq, Terraform, talosctl and kubectl using your distribution's packages or official binaries.
- **Windows:** run Terraform from Git Bash with the required CLI tools available in PATH. Ensure Git Bash is selected before any other Bash implementation.
- **macOS:** install the required tools and GNU Coreutils using Homebrew. The system Bash is sufficient for the tested scenarios.

On macOS:

```bash
brew install coreutils jq
export PATH="$(brew --prefix coreutils)/libexec/gnubin:$PATH"
```

Add the PATH setting to your shell startup file to make it persistent. Install Terraform, talosctl and kubectl separately if not already available.

### Tested environments

The following versions were used during cross-platform lifecycle testing. They are not additional minimum version requirements.

| Component | Linux | Windows (Git Bash) | macOS |
|---|---|---|---|
| OS / architecture | Ubuntu 24.04.4 / amd64 | Windows / amd64 | macOS 26.6.2 / arm64 |
| Bash | 5.2.21 | 5.2.37 | 3.2.57 |
| Terraform | 1.17.3 | 1.17.2 | 1.16.6 |
| talosctl | 1.14.8 | 1.14.6 | 1.14.4 |
| kubectl | 1.37.4 | Not recorded | 1.22.0* |
| Helm CLI (optional) | 4.3.3 | Not recorded | 3.17.0 |
| Git | 2.43.0 | Not recorded | 2.50.1 |

\* The macOS lifecycle tests succeeded with kubectl 1.22.0, but this version is outside the supported Kubernetes version skew. Use a compatible kubectl version instead.

See [versions.tf](versions.tf) for provider requirements and the [HA example lock file](examples/ha-cluster/.terraform.lock.hcl) for resolved provider versions.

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
| [etcd-backup](addons/etcd-backup/README.md) | `false` |

Most addons are managed through Talos manifests. Prometheus is installed as a separate Terraform Helm release after prerequisite reconciliation. Prometheus Operator CRDs are managed separately and enabled by default.

With Cilium selected, the module can bootstrap a Gateway with a dedicated VIP using LB IPAM and L2 Announcements. MetalLB can coexist and handle ordinary LoadBalancer Services without a class. Optional [JSON access logs](addons/cilium/README.md#gateway-access-logs) are enabled through `cilium_gateway_access_logs_enabled` (default `false`). See [Cilium Gateway API](addons/cilium/README.md#gateway-api).

## Configuration

- [Nodepools](examples/ha-cluster/README.md#nodepools)
- [Networking](examples/ha-cluster/README.md#networking)
- [Node anti-affinity](#node-anti-affinity)
- [Kubernetes addons](examples/ha-cluster/README.md#kubernetes-addons)
- [Lifecycle configuration](examples/ha-cluster/README.md#lifecycle-configuration)

See [variables.tf](variables.tf) for all module inputs and [outputs.tf](outputs.tf) for outputs.

### Node anti-affinity

The module can create native vSphere DRS VM anti-affinity rules to distribute Kubernetes nodes across ESXi hosts. Control-plane and worker nodes are managed independently, with one rule per node type across all corresponding nodepools.

| Variable | Default | Description |
|---|---|---|
| `vsphere_compute_cluster` | `null` | Compute cluster name or inventory path; required when at least one anti-affinity rule is created. |
| `control_plane_anti_affinity` | `"disabled"` | Anti-affinity policy for control-plane nodes. |
| `worker_anti_affinity` | `"disabled"` | Anti-affinity policy for worker nodes. |

| Policy | Behavior |
|---|---|
| `disabled` | No rule is managed for this node type. |
| `preferred` | DRS attempts to separate VMs whenever possible; placement may violate the rule when necessary. |
| `required` | Mandatory separation; insufficient eligible hosts may prevent VM placement, migration or recovery operations. |

Example configuration:

```hcl
vsphere_compute_cluster     = "compute-cluster"
control_plane_anti_affinity = "preferred"
worker_anti_affinity        = "preferred"
```

Rules are created only when the corresponding node type has at least two VMs and its policy is not `disabled`. Terraform derives rule membership from the managed VM IDs. Scaling down to one node removes the corresponding rule; scaling back up recreates it. Existing unrelated DRS rules are not managed by the module.

The module does not enable DRS or pin VMs to specific hosts. Actual placement and automatic migration depend on DRS configuration, available resources and other placement constraints. Separate rules do not prevent a control-plane VM and a worker VM from sharing a host.

The module defaults to `disabled` for backward compatibility. The HA example uses `preferred`; set both policies to `disabled` if DRS is unavailable. Before using `required`, ensure sufficient eligible hosts for each node type, including during maintenance and host failures. The `preferred` mode was tested on an existing cluster, including scaling down and back up; `required` and in-place rule membership updates were not separately tested.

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
- Protect S3 credentials and etcd snapshots, which may contain sensitive data. S3 credentials are stored in Terraform state and Talos configuration.

Sensitive Terraform values are not encrypted merely by being marked sensitive.
