**English** | [Русский](README.ru.md)

# HA Cluster Example

Deploy and manage a highly available Talos Linux Kubernetes cluster on VMware vSphere using [terraform-vsphere-kubernetes](../../README.md).

## Table of contents

- [Prerequisites](#prerequisites)
- [Deployment](#deployment)
- [Accessing the cluster](#accessing-the-cluster)
- [Nodepools](#nodepools)
- [Networking](#networking)
- [Kubernetes addons](#kubernetes-addons)
- [Lifecycle configuration](#lifecycle-configuration)
- [Cluster scaling](#cluster-scaling)
- [Talos OS upgrades](#talos-os-upgrades)
- [Kubernetes upgrades](#kubernetes-upgrades)
- [Full cluster destruction](#full-cluster-destruction)
- [Useful commands](#useful-commands)
- [Important notes](#important-notes)

## Prerequisites

See the [module requirements](../../README.md#requirements). OpenSSL is additionally required for optional kubelet certificate verification.

## Deployment

Run commands from `examples/ha-cluster`.

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` to configure vSphere inventory, Talos template, cluster name, nodepools, networking, versions and addons. See [terraform.tfvars.example](terraform.tfvars.example) for the complete example configuration.

Provide the vSphere password securely:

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

Configure `control_plane_nodepools` and `worker_nodepools` in `terraform.tfvars`. Each pool has a name, CPU and memory Hot Add settings, and a map of nodes. Each node defines CPU, memory, disk size, static IP, gateway and DNS servers.

VM names follow `<nodepool-name>-<node-name>`, for example `talos-control-plane-1` or `talos-worker-1`.

Set `bootstrap_node_name` to the full name of the initial control-plane node. Do not change it casually after bootstrap. Prefer three control-plane nodes for HA.

## Networking

Configure static IP addresses, gateways, DNS and NTP servers for your environment. The Kubernetes API VIP (`control_plane_vip`) must be unused and reachable on the selected network. Use actual control-plane addresses for Talos API access, not the Kubernetes VIP.

Flannel is deployed as the cluster CNI.

```hcl
ipv6_enabled = false
```

This disables IPv6 on the configured primary Talos network interface only. Loopback and internal interfaces retain IPv6 support. The default is `true`. This option does not configure Kubernetes dual-stack networking.

## Kubernetes addons

Addons are deployed through Talos inline manifests rendered from Helm charts, without separate Terraform Helm releases.

| Variable | Default | Description |
|---|---|---|
| `talos_ccm_enabled` | `false` | Enable kubelet serving CSR approval |
| `talos_ccm_helm_version` | `"0.5.8"` | Talos CCM chart version |
| `talos_ccm_replicas` | `2` | CCM replicas |
| `metrics_server_enabled` | `true` | Enable Metrics Server |
| `metrics_server_helm_version` | `"3.14.0"` | Metrics Server chart version |
| `metrics_server_replicas` | `2` | Metrics Server replicas |

Example configuration:

```hcl
talos_ccm_enabled      = true
talos_ccm_helm_version = "0.5.8"
talos_ccm_replicas     = 2
metrics_server_enabled      = true
metrics_server_helm_version = "3.14.0"
metrics_server_replicas     = 2
```

### Talos CCM

Talos CCM enables automatic kubelet serving CSR approval using the `node-csr-approval` controller. The `cloud-node` controller is disabled. With CCM enabled, kubelet serving certificates are issued by the Kubernetes CA and Metrics Server verifies their TLS certificates.

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=talos-cloud-controller-manager -o wide
kubectl get csr
kubectl -n kube-system get lease cloud-controller-manager-talos
```

Kubelet serving CSRs should become `Approved,Issued`.

### Metrics Server

Metrics Server provides resource metrics for `kubectl top` and resource-based autoscaling. Without Talos CCM it uses `--kubelet-insecure-tls` for compatibility with self-signed kubelet serving certificates.

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=metrics-server -o wide
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
kubectl top pods -A
```

Both addons use preferred pod anti-affinity, which does not guarantee separate-node placement. Disabling an addon removes its inline manifest from the configuration; existing Kubernetes resources may require explicit cleanup.

### Kubelet TLS verification

With CCM enabled, verify certificates against the Kubernetes CA:

```bash
kubectl config view --raw --minify --flatten -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > kubernetes-ca.crt
for ip in 192.168.43.{10..15}; do echo "=== $ip ==="; openssl s_client -connect "$ip:10250" -CAfile kubernetes-ca.crt -verify_ip "$ip" -verify_return_error </dev/null 2>&1 | grep -Ei 'verification|verify return code|verify error'; done
```

Adjust the IP list for your nodes. Expect `Verify return code: 0 (ok)`. After scale-out, check the new nodes' CSRs, certificates and metrics.

## Lifecycle configuration

| Variable | Default | Description |
|---|---|---|
| `cluster_destroy_guard` | `true` | Protect the last etcd member and retain normal node decommission safeguards |
| `node_drain_delete_emptydir_data_guard` | `true` | Protect local `emptyDir` data during node drain |

Keep `cluster_destroy_guard = true` for normal cluster operations. Set it to `false` only when intentionally destroying the entire cluster.

Setting `node_drain_delete_emptydir_data_guard = false` allows drain to delete local `emptyDir` data. This data is permanently lost. PodDisruptionBudgets remain enforced during normal scale-in.

Apply guard changes separately before removing nodes, because destroy-time hooks use configuration stored in Terraform state.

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
