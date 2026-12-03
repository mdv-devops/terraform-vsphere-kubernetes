# HA Cluster Example

This example deploys a highly available Talos Linux Kubernetes cluster on VMware vSphere using the `terraform-vsphere-kubernetes` module.

The example defines **3 control-plane nodes and 3 worker nodes**, with a Kubernetes API virtual IP (VIP).

## Prerequisites

- Terraform >= 1.16.0 (tested with Terraform 1.17.2)
- VMware vSphere with an existing Talos VM template
- Available datastore, network, resource pool and VM folder
- `talosctl`, `kubectl`, `jq` and Bash
- GNU-compatible utilities, including `timeout`, `base64`, `tee`, `paste` and `sort`
- OpenSSL for optional kubelet certificate verification
- Network connectivity to the cluster nodes and Kubernetes API VIP
- Sufficient control-plane capacity to preserve etcd quorum during maintenance

## Cluster configuration

Node definitions are configured in `main.tf`.

| Node | IP address | CPU | RAM | Disk  |
|---|---|---:|---:|---:|
| talos-control-plane-1 | 192.168.43.10 | 2 | 4096 MB | 40 GB |
| talos-control-plane-2 | 192.168.43.11 | 2 | 4096 MB | 40 GB |
| talos-control-plane-3 | 192.168.43.12 | 2 | 4096 MB | 40 GB |
| talos-worker-1        | 192.168.43.13 | 4 | 4096 MB | 40 GB |
| talos-worker-2        | 192.168.43.14 | 4 | 4096 MB | 40 GB |
| talos-worker-3        | 192.168.43.15 | 4 | 4096 MB | 40 GB |

CPU Hot Add and Memory Hot Add are enabled for both nodepools.

Update the IP addresses and VM resources in `main.tf` before deploying to a different environment.

## Deployment

### 1. Configure variables

Create `terraform.tfvars` in this directory and specify your vSphere and Talos settings:

```hcl
vsphere_user          = "administrator@vsphere.local"
vsphere_server        = "vcenter.example.local"
vsphere_datacenter    = "datacenter"
vsphere_datastore     = "datastore"
vsphere_network       = "network"
vsphere_resource_pool = "resource-pool"
vsphere_folder        = "DevOps"
talos_template_name   = "talos-template"

cluster_name        = "talos-kubernetes"
control_plane_vip   = "192.168.43.20"
talos_version       = "v1.14.6"
kubernetes_version  = "v1.37.0"
bootstrap_node_name = "talos-control-plane-1"

ntp_servers = ["192.168.43.2"]
```

Set the vSphere password through an environment variable rather than committing it to the repository:

```bash
export TF_VAR_vsphere_password="YOUR_PASSWORD"
```

The example provider uses `allow_unverified_ssl = true`, which is suitable only for a trusted laboratory environment. Use verified TLS certificates for production deployments.

### 2. Initialize and validate

```bash
terraform init
terraform validate
```

### 3. Review and apply

```bash
terraform plan
terraform apply
```

Review the proposed VM, nodepool and lifecycle changes before approving the operation.

## Accessing the cluster

Export the generated configurations:

```bash
umask 077
terraform output -raw kubeconfig > kubeconfig
terraform output -raw talosconfig > talosconfig
```

Configure the CLI tools:

```bash
export KUBECONFIG="$PWD/kubeconfig"
export TALOSCONFIG="$PWD/talosconfig"
```

Verify Kubernetes:

```bash
kubectl get nodes -o wide
kubectl get pods -A
```

Verify Talos cluster health using control-plane Talos API endpoints:

```bash
talosctl --talosconfig talosconfig --nodes 192.168.43.10 version
talosctl --endpoints 192.168.43.10,192.168.43.11,192.168.43.12 --nodes 192.168.43.10 health --control-plane-nodes 192.168.43.10,192.168.43.11,192.168.43.12 --worker-nodes 192.168.43.13,192.168.43.14,192.168.43.15 --wait-timeout 2m
talosctl --talosconfig talosconfig --endpoints 192.168.43.10 --nodes 192.168.43.10 etcd members
```

Adjust the explicit control-plane and worker IP lists after scaling. This avoids relying on potentially stale Talos discovery membership.

The Kubernetes API VIP (`192.168.43.20`) is intended for Kubernetes API access. Use real control-plane addresses as Talos API endpoints.

## Kubernetes addons

The HA cluster example enables Talos CCM and Metrics Server with two replicas of each addon.

Both addons are deployed through Talos inline manifests and use preferred pod anti-affinity.

### Talos CCM

Talos CCM automatically approves kubelet serving certificate signing requests using the `node-csr-approval` controller.

Verify the deployment:

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=talos-cloud-controller-manager -o wide
```

Inspect certificate signing requests:

```bash
kubectl get csr
```

Kubelet serving CSRs should reach the `Approved,Issued` state.

Check leader election:

```bash
kubectl -n kube-system get lease cloud-controller-manager-talos
```

Inspect controller logs:

```bash
kubectl -n kube-system logs -l app.kubernetes.io/name=talos-cloud-controller-manager --prefix=true --tail=100
```

### Metrics Server

Verify the deployment and metrics API:

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=metrics-server -o wide
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
kubectl top pods -A
```

Inspect Metrics Server arguments:

```bash
kubectl -n kube-system get deployment metrics-server -o jsonpath='{.spec.template.spec.containers[0].args}'
```

When Talos CCM is enabled, the arguments should not include `--kubelet-insecure-tls`.

### Kubelet TLS verification

Extract the Kubernetes CA certificate from the current kubeconfig:

```bash
kubectl config view --raw --minify --flatten -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > kubernetes-ca.crt
```

Verify kubelet serving certificates across all six nodes:

```bash
for ip in 192.168.43.{10..15}; do echo "=== $ip ==="; openssl s_client -connect "$ip:10250" -CAfile kubernetes-ca.crt -verify_ip "$ip" -verify_return_error </dev/null 2>&1 | grep -Ei 'verification|verify return code|verify error'; done
```

Expected result for every node:

```text
Verification: OK
Verify return code: 0 (ok)
```

### Certificate verification after scaling

After adding a new worker node, verify that:

- The node joins the cluster and becomes Ready.
- Its kubelet serving CSR is automatically approved and issued.
- Its serving certificate is trusted by the Kubernetes CA.
- Metrics Server collects metrics from the new node.

No manual CSR approval or machine configuration patching should be required.

## Cluster scaling

Scale control-plane or worker nodepools by adding or removing node definitions in `main.tf`, then run:

```bash
terraform plan
terraform apply
```

### Scale-out

New VMs are provisioned from the Talos template and receive their machine configurations. The lifecycle workflow waits for the new nodes to join the cluster and reconciles their Talos OS and Kubernetes versions with the configured targets.

### Scale-in

Removing node definitions triggers the Terraform-managed decommission workflow before VM removal:

1. Serialize decommission operations using a local filesystem lock. Worker decommission hooks complete before control-plane hooks.
2. Validate node identity and relevant cluster state, then cordon and drain the node.
3. For control-plane nodes, verify etcd membership and quorum, record expected surviving members in a VM UUID-specific journal, gracefully leave etcd and verify the survivors.
4. Shut down decommissioned nodes and remove their VMs through Terraform.
5. Wait for stale Kubernetes node objects to become NotReady or Unknown, verify identity and absence from etcd, and remove them only when the Talos API check no longer succeeds.
6. Verify the remaining cluster health using the desired node IP lists.

Drain respects PodDisruptionBudgets and does not force eviction or delete `emptyDir` data. If drain is blocked, resolve the workload constraints before retrying. The workflow stops when safety checks fail. A failed operation may leave a node cordoned or partially decommissioned; inspect its state and logs before retrying or restoring the original topology.

**Important:** The last etcd member is protected from removal. A two-member etcd cluster requires both members for quorum and tolerates no member failure; a single-member cluster has no redundancy. Prefer three control-plane nodes for HA. Review the plan before scaling. Combined scaling and version upgrades have not been validated as a single operation.

## Talos OS upgrades

Change `talos_version` in `terraform.tfvars`, then review and apply the plan:

```bash
terraform plan
terraform apply
```

The module performs Talos OS rolling reconciliation: it detects node versions, checks cluster health, upgrades control-plane nodes sequentially, then upgrades workers. Nodes already at the target version are skipped. It waits for Talos API availability and Kubernetes node readiness as part of the workflow.

If an upgrade command fails, the workflow waits for the node to report the target Talos version, then checks readiness and health. It does not blindly reissue an upgrade command whose outcome is uncertain. If recovery cannot be verified, Terraform stops and retains the diagnostic log.

This recovery logic is implemented but has not yet been validated against a real network failure. Talos OS downgrades are not supported by the automated workflow.

## Kubernetes upgrades

Change `kubernetes_version` in `terraform.tfvars`, then run:

```bash
terraform plan
terraform apply
```

The module uses `talosctl upgrade-k8s` to reconcile the cluster with the requested Kubernetes version, including after scale-out when newly created nodes may start with an older version.

Talos OS reconciliation runs before Kubernetes reconciliation when both are required. The lifecycle also reconciles manifests when configured versions or relevant manifest inputs change and verifies cluster health. Confirm version compatibility and cluster health before upgrading.

The Kubernetes upgrade script allows up to three attempts for recognized transient network failures during image pre-pull, with a 30-second delay between attempts. Before retrying, it checks the API version, node readiness and cluster health. Retry eligibility depends on the Talos CLI log format; failures indicating component updates, authentication or certificate errors, or unrecognized errors stop the workflow. Both upgrade scripts use bounded kubeconfig retrieval attempts and polling for readiness.

Automatic network retry has not yet been validated with an actual network failure. A previous combined upgrade completed successfully after a fresh Terraform plan and apply following a pre-pull connection reset. A brief Kubernetes API VIP interruption was also observed during that upgrade; uninterrupted API availability is not guaranteed.

## Tested scenarios

The following operations have been tested in the laboratory vSphere environment:

| Scenario | Status |
|---|---|
| Initial HA cluster deployment (3+3) | Passed |
| Scale-out from 1+2 to 3+3 | Passed |
| Scale-in from 3+3 to 2+2 | Passed |
| Scale-in from 2+2 to 1+2 | Passed with recovery |
| Scale-in from 3+3 to 1+2 in one apply | Passed |
| Sequential etcd member removal and decommission locking | Passed |
| Talos OS rolling upgrade | Passed |
| Kubernetes rolling upgrade | Passed |
| Combined Talos v1.14.5 → v1.14.6 and Kubernetes v1.36.5 → v1.37.0 upgrade | Passed |
| Idempotency after scaling and upgrades | Passed |
| Sensitive store credential rotation and destroy-time access | Passed |
| In-place migration of six decommission resources to sensitive store | Passed |
| Real node decommission using sensitive store | Pending validation |
| Automatic Kubernetes network retry and Talos upgrade recovery | Pending validation |
| Updated lifecycle log cleanup | Pending validation |
| Full cluster destruction with current lifecycle | Pending implementation |

These results cover earlier lifecycle revisions and individual changes; the complete updated workflow still requires end-to-end validation. They do not establish production readiness.

## Useful commands

Run these commands from the `examples/ha-cluster` directory. After exporting `KUBECONFIG` and `TALOSCONFIG` as shown above, the CLI tools can use those files automatically. Replace IP addresses if your nodepool configuration differs.

### Terraform

Initialize or upgrade providers:

```bash
terraform init -upgrade
```

Validate and inspect configuration:

```bash
terraform fmt -check -recursive
terraform validate
terraform plan
terraform state list
terraform output
```

### Kubernetes

Inspect nodes, versions, resource usage and workloads:

```bash
kubectl get nodes -o wide
kubectl top nodes
kubectl get pods -A -o wide
kubectl get pods -n kube-system -o wide
kubectl describe node talos-control-plane-1
kubectl version
MSYS2_ARG_CONV_EXCL='*' kubectl get --raw='/readyz?verbose'
```

`kubectl top` requires Metrics Server to be available.

### Talos Linux

Inspect Talos versions, health, membership, services, logs and networking:

```bash
talosctl --nodes 192.168.43.10 version
talosctl --endpoints 192.168.43.10,192.168.43.11,192.168.43.12 --nodes 192.168.43.10 health --control-plane-nodes 192.168.43.10,192.168.43.11,192.168.43.12 --worker-nodes 192.168.43.13,192.168.43.14,192.168.43.15 --wait-timeout 2m
talosctl --nodes 192.168.43.10 get members
talosctl --nodes 192.168.43.10 get machineconfig
talosctl --nodes 192.168.43.10 services
talosctl --nodes 192.168.43.10 logs kubelet --tail 100
talosctl --nodes 192.168.43.10 dmesg
talosctl --nodes 192.168.43.10 get addresses
talosctl --nodes 192.168.43.10 get routes
```

### etcd

Check etcd membership, status, alarms and logs:

```bash
talosctl --nodes 192.168.43.10 etcd members
talosctl --nodes 192.168.43.10 etcd status
talosctl --nodes 192.168.43.10 etcd alarm list
talosctl --nodes 192.168.43.10 logs etcd --tail 100
```

Verify etcd health and quorum before removing or upgrading control-plane nodes.

### Scaling verification

After changing the nodepool definitions and applying Terraform:

```bash
terraform plan
terraform apply
kubectl get nodes -o wide
talosctl --nodes 192.168.43.10 get members
talosctl --nodes 192.168.43.10 etcd members
```

### Upgrade verification

Check Talos versions across all six nodes (Git Bash):

```bash
for ip in 192.168.43.{10..15}; do echo "=== $ip ==="; talosctl --nodes "$ip" version; done
```

Check Kubernetes versions and node readiness:

```bash
kubectl get nodes -o custom-columns=NAME:.metadata.name,VERSION:.status.nodeInfo.kubeletVersion,READY:.status.conditions[?(@.type=="Ready")].status
kubectl get pods -n kube-system -o wide
talosctl --endpoints 192.168.43.10,192.168.43.11,192.168.43.12 --nodes 192.168.43.10 health --control-plane-nodes 192.168.43.10,192.168.43.11,192.168.43.12 --worker-nodes 192.168.43.13,192.168.43.14,192.168.43.15 --wait-timeout 2m
```

### Troubleshooting

Inspect nodes, non-running pods and recent events:

```bash
kubectl get nodes -o wide
kubectl get pods -A --field-selector=status.phase!=Running,status.phase!=Succeeded
kubectl get events -A --sort-by=.metadata.creationTimestamp
```

Inspect a problematic Talos node:

```bash
talosctl --nodes 192.168.43.12 logs kubelet --tail 200
talosctl --endpoints 192.168.43.10 --nodes 192.168.43.12 version
talosctl --nodes 192.168.43.12 services
```

### Destroy the cluster

Full cluster destruction is currently under development. The current decommission workflow protects the last etcd member and cannot reliably distinguish full destruction from ordinary scale-in.

**Do not run `terraform destroy` against the current lifecycle implementation.** It may partially decommission the cluster before stopping. Full destruction instructions will be added after the workflow has been implemented and validated.

## Important notes

- The example uses static IPv4 addresses.
- The Kubernetes API VIP must be unused and reachable on the selected network.
- Do not commit `terraform.tfvars`, `terraform.tfstate`, kubeconfig or talosconfig.
- Store Terraform state, saved plans and historical state backups securely. Generated credentials and VM configuration may contain secrets.
- Decommission credentials use Terraform sensitive store to suppress normal CLI display; this does not encrypt state or prevent access through raw JSON output.
- Do not commit saved plans, `.terraform/`, lifecycle logs, decommission journals or local variable-file backups.
- Successful lifecycle operations are intended to print and remove their logs; failed operations retain diagnostic logs. Updated log cleanup still requires integration testing.
- Decommission journals are tied to VM UUIDs and retained for recovery. Automatic cleanup of obsolete journals is not yet implemented.
- Decommission locking is local to the execution filesystem. Do not run concurrent lifecycle operations from separate working directories or hosts.
- VM CPU and memory changes may require a restart.
- Maintain etcd quorum when scaling control-plane nodes down.
- Use backups and a tested recovery procedure before disruptive upgrades.
- This example is intended for laboratory and development environments; production use requires additional operational safeguards.
