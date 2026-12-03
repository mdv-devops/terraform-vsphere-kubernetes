# terraform-vsphere-kubernetes

Terraform module for deploying and managing Talos Linux Kubernetes clusters on VMware vSphere.

The module supports cluster provisioning, nodepool scaling, Talos OS rolling upgrades, and Kubernetes version upgrades.

## Features

- Provision Talos Linux virtual machines from an existing vSphere template.
- Configure multiple control-plane and worker nodes using nodepools.
- Scale control-plane and worker nodepools up or down through Terraform.
- Configure static IP addresses, gateways, DNS and NTP servers.
- Configure a Kubernetes API Virtual IP (VIP).
- Enable CPU Hot Add and Memory Hot Add per nodepool.
- Generate Talos machine configurations and credentials.
- Bootstrap the Kubernetes cluster.
- Install Flannel CNI.
- Deploy Metrics Server through Talos inline manifests.
- Optionally deploy Talos Cloud Controller Manager (CCM) for automatic kubelet serving certificate approval.
- Enable secure kubelet TLS verification in Metrics Server when Talos CCM is enabled.
- Support configurable addon replicas with preferred pod anti-affinity.
- Perform automated Talos OS rolling upgrades.
- Perform Kubernetes version upgrades through Talos.
- Reconcile newly added nodes with the configured Talos and Kubernetes versions.
- Export kubeconfig and talosconfig.
- Serialize node decommission operations with etcd quorum protection.
- Remove stale Kubernetes node objects and verify remaining cluster health.
- Store decommission credentials in Terraform sensitive store.
- Support bounded network retries and upgrade outcome verification (integration validation pending).

## Requirements

- VMware vSphere with an existing datacenter, datastore, network and resource pool.
- Talos Linux VM template available in vSphere.
- Terraform >= 1.16.0 with the required providers (lifecycle sensitive store tested with Terraform 1.17.2).
- Network connectivity to the Talos nodes and Kubernetes API.
- `talosctl`, `kubectl`, `jq` and Bash for lifecycle scripts.
- GNU-compatible utilities, including `timeout`, `base64`, `tee` and `paste`.
- Sufficient control-plane capacity to maintain etcd quorum during scaling and maintenance.

## Repository structure

```text
.
├── addons/
│   └── metrics-server/
├── examples/
│   ├── single-control-plane/
│   └── ha-cluster/
├── templates/
├── data.tf
├── lifecycle.tf
├── metrics_server.tf
├── nodepool.tf
├── outputs.tf
├── talos.tf
├── variables.tf
├── versions.tf
└── vsphere_vm.tf
```

The repository root contains the reusable Terraform module.

The `examples/single-control-plane` directory demonstrates a basic cluster deployment. The `examples/ha-cluster` directory demonstrates a highly available cluster with multiple control-plane and worker nodes.

## Quick start

1. Navigate to an example directory:

   ```bash
   cd examples/ha-cluster
   ```

2. Review `main.tf` and adjust the nodepool settings, IP addresses, VM resources and vSphere parameters for your environment.

3. Configure sensitive variables securely, for example:

   ```bash
   export TF_VAR_vsphere_password="YOUR_PASSWORD"
   ```

4. Initialize Terraform:

   ```bash
   terraform init
   ```

5. Validate and review the deployment:

   ```bash
   terraform validate
   terraform plan
   ```

6. Deploy the cluster:

   ```bash
   terraform apply
   ```

7. Export the generated configurations (when exposed by the example root module):

   ```bash
   terraform output -raw kubeconfig > kubeconfig
   terraform output -raw talosconfig > talosconfig
   ```

## Nodepools

Control-plane and worker nodes are configured through separate nodepool definitions.

Each nodepool supports:

- `name` — nodepool name.
- `cpu_hot_add_enabled` — enable CPU Hot Add.
- `memory_hot_add_enabled` — enable Memory Hot Add.
- `nodes` — map of virtual machines and their configurations.

Each node defines CPU, memory, disk size, static IP address, gateway and DNS servers.

Virtual machine names are generated using:

```text
<nodepool-name>-<node-name>
```

For example:

```text
talos-control-plane-1
talos-control-plane-2
talos-control-plane-3
talos-worker-1
talos-worker-2
talos-worker-3
```

## Cluster scaling

The module supports scaling control-plane and worker nodepools by modifying their node definitions.

### Scale-out

1. Add new node definitions to the appropriate nodepool.
2. Run `terraform plan` to review the changes.
3. Run `terraform apply`.

Terraform provisions the additional virtual machines, applies their Talos machine configurations, and reconciles the nodes with the configured Talos and Kubernetes versions.

### Scale-in

1. Remove the corresponding node definitions from the nodepool.
2. Run `terraform plan` and verify which resources will be destroyed.
3. Run `terraform apply`.

Node removal uses a dedicated decommission workflow instead of Talos machine reset operations:

1. Serialize decommission operations using a local filesystem lock; process workers before control-plane nodes.
2. Verify node identity and, for control-plane nodes, etcd membership and health.
3. Cordon and drain the node without bypassing PodDisruptionBudgets or forcibly deleting `emptyDir` data.
4. For control-plane nodes, gracefully leave etcd and verify the remaining members and quorum.
5. Shut down the node before Terraform removes its VM.
6. Remove stale Kubernetes node objects after verifying that the nodes are no longer active or etcd members.
7. Verify the health of the remaining cluster.

Control-plane decommission journals are associated with VM UUIDs and retained for recovery. Automatic cleanup of obsolete journals is pending. Failed operations stop the workflow and retain diagnostic logs.

Laboratory tests have covered scale-out from 1+2 to 3+3, scale-in from 3+3 to 2+2, and scale-in from 3+3 to 1+2 in a single apply (control-plane + worker counts). The transition from 2+2 to 1+2 required recovery after a transient TLS error.

A two-member etcd cluster requires both members for quorum. A single-member cluster has no etcd redundancy. The workflow blocks removal of the last etcd member.

### Full cluster destruction

Full cluster destruction is under development. The current workflow cannot reliably distinguish full destruction from ordinary scale-in and protects the last etcd member. Do not run `terraform destroy` until the full destruction workflow has been implemented and validated.

## Kubernetes networking

The module configures a Kubernetes API Virtual IP for control-plane access and deploys Flannel as the cluster CNI.

The VIP must be available on the configured network and reachable from Kubernetes clients.

## Kubernetes addons

Kubernetes addons are rendered from Helm charts using the Terraform Helm provider and deployed through Talos `KubeInlineManifestConfig` resources.

A separate Helm release is not required.

### Talos Cloud Controller Manager

The module optionally deploys Talos Cloud Controller Manager (CCM) to automatically approve kubelet serving certificate signing requests (CSRs).

Only the `node-csr-approval` controller is enabled. The `cloud-node` controller is disabled, leaving cloud provider integration to a separate implementation.

When Talos CCM is enabled:

- Kubelet `serverTLSBootstrap` is enabled on all control-plane and worker nodes.
- Talos CCM automatically approves eligible kubelet serving CSRs.
- Kubelet serving certificates are issued by the Kubernetes CA.
- Metrics Server validates kubelet TLS certificates.
- Newly provisioned nodes automatically receive trusted serving certificates.

Talos CCM runs on control-plane nodes with leader election and preferred pod anti-affinity.

### Metrics Server

Metrics Server provides Kubernetes resource metrics for `kubectl top` and resource-based autoscaling.

When Talos CCM is enabled, Metrics Server operates without the `--kubelet-insecure-tls` argument.

When Talos CCM is disabled, Metrics Server uses `--kubelet-insecure-tls` for compatibility with self-signed kubelet serving certificates.

### Addon configuration

| Variable | Default | Description |
|---|---|---|
| `talos_ccm_enabled` | `false` | Enable Talos CCM for kubelet CSR approval |
| `talos_ccm_helm_version` | `"0.5.8"` | Talos CCM Helm chart version |
| `talos_ccm_replicas` | `2` | Number of Talos CCM replicas |
| `metrics_server_enabled` | `true` | Enable Metrics Server |
| `metrics_server_helm_version` | `"3.14.0"` | Metrics Server Helm chart version |
| `metrics_server_replicas` | `2` | Number of Metrics Server replicas |

Example module configuration:

```hcl
talos_ccm_enabled      = true
talos_ccm_helm_version = "0.5.8"
talos_ccm_replicas     = 2

metrics_server_enabled      = true
metrics_server_helm_version = "3.14.0"
metrics_server_replicas     = 2
```

Both addons use preferred pod anti-affinity to distribute replicas across available nodes without preventing scheduling in smaller clusters.

Preferred anti-affinity does not guarantee that replicas are placed on separate nodes.

### Addon lifecycle

Addon manifests are managed through Talos machine configurations rather than Terraform `helm_release` resources.

Disabling an addon removes its corresponding inline manifest from the generated machine configuration. Previously deployed Kubernetes resources may require explicit cleanup.

Automatic addon removal and fresh cluster bootstrap with Talos CCM enabled require additional validation.

## Talos OS upgrades

The module supports automated rolling upgrades of Talos OS using `talosctl`.

The workflow:

1. Detects the installed Talos version on each node.
2. Compares installed versions with the configured target version.
3. Waits for the expected Kubernetes nodes to become Ready.
4. Checks cluster health before upgrades.
5. Upgrades control-plane nodes sequentially, followed by workers.
6. Waits for the Talos API and Kubernetes node readiness after each upgrade.
7. Verifies versions and cluster health at the end.

Nodes already running the target version are skipped. Newly provisioned nodes from older Talos templates can be reconciled to the target version.

If an upgrade command fails, the workflow waits for the node to become reachable and verifies whether the target version was installed. It does not blindly reissue the upgrade command when the outcome is uncertain. If recovery cannot be verified, Terraform stops and retains the diagnostic log.

Health checks use explicit expected control-plane and worker addresses to avoid relying on stale discovery records. The new failure-recovery logic requires integration validation.

Automated Talos OS downgrades are not supported.

## Kubernetes upgrades

The module supports automated Kubernetes version upgrades using `talosctl upgrade-k8s`.

Kubernetes version reconciliation runs after Talos OS reconciliation, including when newly added nodes start with an older Kubernetes version.

Recognized transient network failures during image pre-pull can trigger up to three upgrade attempts, with a 30-second delay between attempts. Before retrying, the workflow checks cluster health and verifies that component upgrades have not started according to the command log. Unknown errors or failures after component upgrades have started stop the workflow. This retry logic has not yet been validated against real network failures.

After successful version reconciliation, the lifecycle workflow reconciles Kubernetes manifests when required and verifies cluster health. Topology-only changes do not trigger manifest reconciliation.

Before upgrading:

- Review the Terraform execution plan.
- Verify control-plane and etcd health.
- Confirm Talos and Kubernetes version compatibility.
- Ensure backups and a tested recovery procedure are available.
- Avoid unrelated disruptive infrastructure changes during upgrades.

## Important limitations

- Control-plane scale-down must preserve etcd quorum.
- Scaling down to a single control-plane node reduces availability; two etcd members also provide no member-failure tolerance.
- Full cluster destruction is not yet supported by the current decommission workflow.
- Drain may fail when workloads are protected by PDBs or use `emptyDir` volumes.
- Decommission locking is local to the Terraform execution directory; interrupted processes may leave stale locks.
- Automatic cleanup of obsolete decommission journals is pending.
- Zero-downtime upgrades are not guaranteed; a temporary Kubernetes API VIP interruption was observed during testing.
- Automatic network retry, upgrade recovery and updated log cleanup require integration validation.
- VM resource changes may require shutdown and restart.
- Rolling VM hardware maintenance is not automatically orchestrated.
- Automated Talos OS and Kubernetes downgrades are not supported.
- Production use requires appropriate backup, monitoring and recovery procedures.

## Security

Talos machine configurations, Kubernetes credentials and Terraform state may contain sensitive information.

- Store Terraform state in a secured backend.
- Decommission credentials are stored in `terraform_data.store` with sensitive output and are excluded from ordinary resource input/output maps.
- Sensitive store masks normal CLI output; it does not encrypt Terraform state or saved plans.
- Protect historical state backups and saved plans, including those created before credential migration.
- Do not commit `terraform.tfstate`, state backups, saved plans, `terraform.tfvars`, kubeconfig, talosconfig, lifecycle logs or decommission journals.
- Restrict access to vSphere VM configuration properties.
- Use environment variables or a secrets-management solution for credentials.
- Restrict access to Terraform execution environments and generated configuration files.

## Testing and validation

The module has been tested in a laboratory VMware vSphere environment.

| Scenario | Status |
|---|---|
| Initial Kubernetes cluster provisioning       | Tested |
| Multiple control-plane and worker nodes       | Tested |
| Single-node scale-out                         | Tested |
| Multiple-node scale-out                       | Tested |
| Single control-plane scale-in                 | Tested |
| Single worker scale-in                        | Tested |
| Multiple worker scale-in                      | Tested |
| Talos OS rolling upgrade                      | Tested |
| Kubernetes version upgrade                    | Tested |
| Version reconciliation after scale-out        | Tested |
| Talos CCM deployment through inline manifests | Tested |
| Automatic kubelet serving CSR approval        | Tested |
| Kubelet certificate validation                | Tested |
| Metrics Server with secure kubelet TLS        | Tested |
| Talos CCM leader election and failover        | Tested |
| Automatic certificate issuance on scale-out   | Tested |
| Worker scale-in with Talos CCM enabled        | Tested |
| Terraform idempotency with addons enabled     | Tested |
| Scale-out from 1+2 to 3+3 | Passed |
| Scale-in from 3+3 to 2+2 | Passed |
| Scale-in from 2+2 to 1+2 | Passed |
| Scale-in from 3+3 to 1+2 in a single apply | Passed |
| Sequential etcd member removal | Passed |
| Concurrent decommission serialization | Passed |
| Combined Talos OS and Kubernetes upgrade (1.14.5 / 1.36.5 to 1.14.6 / 1.37.0) | Passed |
| Terraform idempotency after scaling and upgrades | Passed |
| Sensitive store and in-place credential migration | Passed |
| Real node decommission using sensitive store | Pending validation |
| Automatic network retry during Kubernetes upgrade | Pending validation |
| Talos upgrade failure recovery | Pending validation |
| Updated lifecycle log cleanup | Pending validation |
| Automatic journal cleanup | Pending implementation |
| Full cluster destruction | Pending implementation |
| Fresh cluster bootstrap with Talos CCM        | Pending |
| Talos CCM disable and removal workflow        | Pending |
| Automatic kubelet certificate renewal         | Pending |

## Status

**Active development — core lifecycle and Talos CCM integration validated.**

Provisioning, high-availability cluster deployment, nodepool scaling, Talos OS rolling upgrades, Kubernetes version upgrades and version reconciliation have been tested in a laboratory vSphere environment.

The module supports provisioning, scaling and upgrading. Full cluster destruction, automatic journal cleanup and final end-to-end validation remain pending. The combined upgrade was completed after a second Terraform apply following an image pre-pull network failure; automatic retry has not yet been validated.

Production deployments should include suitable monitoring, backups, disaster recovery procedures and additional failure-recovery testing.
