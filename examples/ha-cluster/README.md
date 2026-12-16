**English** | [Русский](README.ru.md)

# HA Cluster Example

Deploy and manage a highly available Talos Linux Kubernetes cluster on VMware vSphere using [terraform-vsphere-kubernetes](../../README.md).

## Table of contents

- [Prerequisites](#prerequisites)
- [vSphere preparation](#vsphere-preparation)
- [Deployment](#deployment)
- [Accessing the cluster](#accessing-the-cluster)
- [Nodepools](#nodepools)
- [Networking](#networking)
- [Kubernetes addons](#kubernetes-addons)
- [Lifecycle configuration](#lifecycle-configuration)
- [Initial Deployment rebalance](#initial-deployment-rebalance)
- [Cluster scaling](#cluster-scaling)
- [Talos OS upgrades](#talos-os-upgrades)
- [Kubernetes upgrades](#kubernetes-upgrades)
- [Full cluster destruction](#full-cluster-destruction)
- [Useful commands](#useful-commands)
- [Important notes](#important-notes)

## Prerequisites

See the [module requirements](../../README.md#requirements). OpenSSL is additionally required for optional kubelet certificate verification.

## vSphere preparation

Provide an existing Talos VM template, datacenter, datastore, network, resource pool and VM folder. Set `vsphere_server`, `vsphere_user`, `vsphere_datacenter`, `vsphere_datastore`, `vsphere_network`, `vsphere_resource_pool`, `vsphere_folder` and `talos_template_name` in the example configuration. By default, `bash_interpreter` is set to `bash`. If Bash is not available in PATH or a specific Bash installation is required, set `bash_interpreter` to the full path of the Bash executable.

## Deployment

Run commands from `examples/ha-cluster`.

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` to configure vSphere inventory, Talos template, cluster name, nodepools, networking, versions and addons. See [terraform.tfvars.example](terraform.tfvars.example) for the complete example configuration.

Remove the example `vsphere_password` assignment from `terraform.tfvars` and provide the password securely:

```bash
export TF_VAR_vsphere_password="YOUR_PASSWORD"
terraform init
terraform validate
terraform plan
terraform apply
```

Review the proposed changes before approving the apply. If the example provider uses `allow_unverified_ssl = true`, use it only in a trusted lab; configure verified TLS for production.

## Accessing the cluster

```bash
umask 077
terraform output -raw kubeconfig > kubeconfig
terraform output -raw talosconfig > talosconfig
export KUBECONFIG="$PWD/kubeconfig"
export TALOSCONFIG="$PWD/talosconfig"
kubectl get nodes -o wide
kubectl get pods -A
```

Example health check for a three-control-plane, three-worker topology:

```bash
talosctl --endpoints 192.168.43.10 --nodes 192.168.43.10 health --control-plane-nodes 192.168.43.10,192.168.43.11,192.168.43.12 --worker-nodes 192.168.43.13,192.168.43.14,192.168.43.15 --wait-timeout 2m
```

Adjust all addresses and explicit node lists to match your current topology.

## Nodepools

Configure `control_plane_nodepools` and `worker_nodepools` in `terraform.tfvars`. Each pool has CPU and memory Hot Add settings, and a map of nodes. Each node defines CPU, memory, disk size, static IP, gateway and DNS servers.

VM names follow `<cluster-name>-<node-name>`, for example `talos-kubernetes-control-plane-1` or `talos-kubernetes-worker-1`.

## Networking

Configure static IP addresses, gateways, DNS and NTP servers for your environment. The Kubernetes API VIP (`control_plane_vip`) must be unused and reachable on the selected network. Use actual control-plane addresses for Talos API access, not the Kubernetes VIP.

The module defaults to Flannel (`cni = "flannel"`). The `terraform.tfvars.example` file includes a ready-to-use Cilium configuration (`cni = "cilium"`). To use Flannel, remove or comment out the entire CNI section before initial deployment.

**Changing the CNI after deployment is prohibited.** To select another CNI, fully destroy the cluster using its original CNI configuration, then deploy a new cluster.

With Cilium, kube-proxy replacement, Hubble, Hubble Relay, Hubble UI and the Gateway API controller are enabled by default. See [Cilium](../../addons/cilium/README.md).

Gateway API CRDs are installed regardless of the CNI. With Flannel, install a separate Gateway API controller if needed. See [Gateway API](../../addons/gateway-api/README.md).

```hcl
ipv6_enabled = false
```

This disables IPv6 on the configured primary Talos network interface only. Loopback and internal interfaces retain IPv6 support. The default is `true`. This option does not configure Kubernetes dual-stack networking.

## Kubernetes addons

Most addons are managed through Talos manifests. Prometheus is installed as a separate Terraform Helm release after prerequisite reconciliation. Prometheus Operator CRDs are managed separately and enabled by default. Configure addons in `terraform.tfvars`.

| Addon | HA example |
|---|---|
| [Talos CCM](../../addons/talos-ccm/README.md) | `true` |
| [Metrics Server](../../addons/metrics-server/README.md) | `true` |
| [cert-manager](../../addons/cert-manager/README.md) | `false` |
| [MetalLB](../../addons/metallb/README.md) | `false` |
| [Cilium](../../addons/cilium/README.md) | `cni = "cilium"` |
| [Gateway API](../../addons/gateway-api/README.md) | Always |
| [Prometheus](../../addons/prometheus/README.md) | `false` |

To enable monitoring, add to `terraform.tfvars`:

```hcl
prometheus_enabled = true
prometheus_helm_version = "94.6.0"
```

Review the plan and apply. Set additional chart values through `prometheus_helm_values`. Grafana is disabled by default. See [Prometheus](../../addons/prometheus/README.md).

## Lifecycle configuration

| Variable | Default | Description |
|---|---|---|
| `cluster_destroy_guard` | `true` | Protect the last etcd member and retain normal node decommission safeguards |
| `node_drain_delete_emptydir_data_guard` | `true` | Protect local `emptyDir` data during node drain |

Keep `cluster_destroy_guard = true` for normal cluster operations. Set it to `false` only when intentionally destroying the entire cluster.

Setting `node_drain_delete_emptydir_data_guard = false` allows drain to delete local `emptyDir` data. This data is permanently lost. PodDisruptionBudgets remain enforced during normal scale-in.

Apply guard changes separately before removing nodes, because destroy-time hooks use configuration stored in Terraform state.

## Initial Deployment rebalance

After bootstrap, manifest reconciliation and installation of Prometheus (if enabled), the module waits for all expected nodes to become Ready and sequentially restarts Deployments with at least two replicas across all namespaces. Each rollout must complete before the next starts; a final Talos health check is performed. DaemonSets, StatefulSets, Jobs and static pods are not restarted.

| Variable | Default | Description |
|---|---|---|
| `rebalance_addons_enabled` | `true` | Enable initial rebalance |
| `rebalance_addons_timeout` | `"300s"` | Timeout for each rollout status wait; positive seconds with `s` suffix |

Placement is best effort and depends on scheduling constraints and affinity. This is not a continuous balancing service. Ordinary applies and addon configuration changes do not trigger another rebalance. Creating or replacing the rebalance resource on an existing cluster can restart user Deployments as well. A failed rollout fails the apply; inspect `kubernetes-rebalance-addons.log` before retrying.

## Cluster scaling

Modify node definitions in `terraform.tfvars`, review the plan and apply:

```bash
terraform plan
terraform apply
```

### Scale-out

Add nodes to the desired nodepool. New VMs join the cluster and are reconciled to the configured Talos and Kubernetes versions.

### Scale-in

Remove nodes from the desired nodepool. The module drains nodes, gracefully removes departing etcd members where applicable, shuts down nodes before VM removal, cleans up stale Kubernetes node objects and checks remaining cluster health. Workers are decommissioned before control-plane nodes.

Keep the cluster destruction guard enabled. If drain is blocked, resolve workload constraints before retrying. Inspect node state and retained logs after a failed operation.

A two-member etcd cluster tolerates no member failure; a single-member cluster has no redundancy. Preserve quorum and sufficient workload capacity. Avoid combining topology changes with version upgrades.

After scaling, verify node readiness and etcd membership:

```bash
kubectl get nodes -o wide
talosctl --nodes 192.168.43.10 etcd members
terraform plan
```

Repeat the health check with the updated node lists.

## Talos OS upgrades

Change `talos_version` in `terraform.tfvars`:

```bash
terraform plan
terraform apply
```

Control-plane nodes are upgraded sequentially, followed by workers. Nodes already running the target version are skipped. The module checks readiness and cluster health.

## Kubernetes upgrades

Change `kubernetes_version` in `terraform.tfvars`:

```bash
terraform plan
terraform apply
```

The module uses `talosctl upgrade-k8s` and reconciles manifests when required. Talos and Kubernetes versions can be changed in the same apply; Talos reconciliation precedes Kubernetes reconciliation.

Before either upgrade, verify version compatibility, cluster health and backups. Automated downgrades are not supported. Uninterrupted API availability is not guaranteed.

## Full cluster destruction

**This operation permanently destroys the cluster and its VMs. Back up any data you need before proceeding.**

1. Keep the existing nodepool definitions unchanged and set the following in `terraform.tfvars`:

   ```hcl
   cluster_destroy_guard = false
   ```

2. Review and apply the guard change while the cluster is still running. This must not remove or replace VMs:

   ```bash
   terraform plan
   terraform apply
   ```

3. Review and execute a full destroy plan:

   ```bash
   terraform plan -destroy -out=destroy.tfplan
   terraform apply destroy.tfplan
   ```

Full destruction skips normal workload drain and permits shutdown of the last etcd member. Do not use the disabled guard for ordinary scaling or targeted destruction. Passing the variable only to the destroy command is insufficient: the guard must first be applied to state.

Verify that `terraform state list` is empty and the cluster VMs are absent in vCenter. Restore `cluster_destroy_guard = true` before deploying another cluster.

If vSphere provider 2.12.0 reports a `Powered off` error during VM deletion, retain the logs, inspect VM power state and Terraform state, then review a new full destroy plan. Do not power on VMs or remove state entries to bypass the error.

## Useful commands

### Terraform

```bash
terraform fmt -check -recursive
terraform validate
terraform plan
terraform state list
```

### Kubernetes

```bash
kubectl get nodes -o wide
kubectl get pods -A -o wide
kubectl get events -A --sort-by=.metadata.creationTimestamp
kubectl version
```

### Talos Linux and etcd

```bash
talosctl --nodes 192.168.43.10 version
talosctl --nodes 192.168.43.10 services
talosctl --nodes 192.168.43.10 logs kubelet --tail 100
talosctl --nodes 192.168.43.10 etcd members
talosctl --nodes 192.168.43.10 etcd status
talosctl --nodes 192.168.43.10 etcd alarm list
```

Use an available control-plane endpoint and adjust addresses as needed.

## Important notes

- Follow the [module security guidance](../../README.md#security).
- Do not run concurrent lifecycle operations from different execution directories or hosts.
- VM hardware changes may require a restart; rolling hardware maintenance is not automatically orchestrated.
- Use appropriate monitoring, backups and tested recovery procedures for production deployments.
