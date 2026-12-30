**English** | [Русский](README.ru.md)

# etcd-backup

[Module](../../README.md) · [HA cluster](../../examples/ha-cluster/README.md)

## Overview

Creates scheduled etcd snapshots and uploads them to external S3-compatible storage (including MinIO). The addon is disabled by default and managed through Talos inline manifests.

The `etcd-backup` CronJob runs in the `etcd-backup` namespace. The `snapshot` init container uses `ghcr.io/siderolabs/talosctl` with the configured Talos version. The `upload` container uses `public.ecr.aws/aws-cli/aws-cli:2.44.8`. A shared `emptyDir` holds the snapshot until upload; no PVC is required.

Objects are stored as `s3://<bucket>/<cluster_name>/etcd-YYYYMMDDTHHMMSSZ.snapshot`. The timestamp is generated in UTC at upload time.

## Requirements

See [module requirements](../../README.md#requirements). Terraform >= 1.16.0. No additional Terraform provider, Helm chart or local AWS CLI is required for the addon.

- An existing S3 bucket and access credentials.
- Network access from backup Pods to the Talos API, S3 API and container registries; working DNS and trusted TLS certificates.
- A Talos version supporting automatic Talos ServiceAccount credentials and the `os:etcd:backup` role.

Example upload-only S3 policy (replace `BUCKET` and `CLUSTER_NAME`):

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": ["s3:PutObject", "s3:AbortMultipartUpload"],
    "Resource": "arn:aws:s3:::BUCKET/CLUSTER_NAME/*"
  }]
}
```

Use separate credentials for listing, downloading and restoring backups. Storage-specific policies, such as KMS permissions, may require additional configuration.

## Configuration

| Variable | Default | Description |
|---|---|---|
| `etcd_backup_enabled` | `false` | Enable addon |
| `etcd_backup_schedule` | `"0 1 * * *"` | Cron schedule in UTC (daily at 01:00) |
| `etcd_backup_s3_endpoint` | `null` | S3 API endpoint URL |
| `etcd_backup_s3_bucket` | `null` | Existing bucket |
| `etcd_backup_s3_region` | `"us-east-1"` | S3 region |
| `etcd_backup_s3_access_key` | `null` | Access key (sensitive) |
| `etcd_backup_s3_secret_key` | `null` | Secret key (sensitive) |

Root module inputs; see [variables.tf](../../variables.tf). The schedule above is the addon default. The root module supplies the cluster name, Talos version and API endpoint automatically.

The CronJob uses `Etc/UTC`, `concurrencyPolicy: Forbid`, a 600-second Job deadline, `backoffLimit: 2`, and history limits of one successful and three failed Jobs. Forbid prevents overlapping scheduled Jobs from the same CronJob, not independently created manual Jobs.

## Installation

In `terraform.tfvars`:

```hcl
etcd_backup_enabled     = true
etcd_backup_schedule    = "0 1 * * *"
etcd_backup_s3_endpoint = "https://s3.example.com"
etcd_backup_s3_bucket   = "etcd-backups"
etcd_backup_s3_region   = "us-east-1"
```

Supply `TF_VAR_etcd_backup_s3_access_key` and `TF_VAR_etcd_backup_s3_secret_key` securely through the environment or a secrets manager. Do not override them with assignments in tfvars.

```bash
terraform plan
terraform apply
```

## Security

The namespace enforces, audits and warns at PodSecurity Restricted. Both containers use UID/GID 1000, `runAsNonRoot`, `fsGroup: 1000`, RuntimeDefault seccomp, read-only root filesystems, no privilege escalation and drop ALL capabilities. Kubernetes ServiceAccount token automount is disabled. The upload container mounts the snapshot read-only and does not mount Talos credentials.

The Talos ServiceAccount requests only `os:etcd:backup`. Talos API access is configured by the root module; allowed roles and namespaces are shared allowlists, not per-namespace role mappings. Restrict access to these namespaces and Talos ServiceAccount resources.

S3 credentials are stored in the `etcd-backup-s3` Secret, Terraform state and Talos machine configuration. Sensitive values and base64 encoding do not provide encryption. Protect state, plans, configuration, Secrets and snapshots (which can contain Kubernetes Secrets). Use HTTPS and storage-side encryption and access controls as appropriate.

## Credentials Rotation

Talos automatically issues and rotates the credentials in the `etcd-backup` Secret. No manual admin talosconfig is required by the Job.

For S3 rotation, supply new Terraform credentials, review the plan and apply. Verify a new backup before revoking old credentials. Existing Jobs may still use the old values; old state versions and snapshots may retain them.

## High Availability

The root module selects the control-plane VIP when configured; otherwise it selects the bootstrap node. With a working VIP and healthy etcd quorum, backups can continue after VIP failover. Without a VIP, the addon does not automatically select another control-plane when the bootstrap node is unavailable.

## Backup Retention

Configure retention using the S3 bucket lifecycle policy. Kubernetes Job history limits do not delete S3 objects. The addon does not create buckets or manage retention, downloads or restore operations. An etcd snapshot does not include persistent volume contents or external databases.

## Verification

```bash
kubectl get namespace etcd-backup --show-labels
kubectl -n etcd-backup get serviceaccounts.talos.dev,secrets,cronjobs
kubectl -n etcd-backup create job --from=cronjob/etcd-backup etcd-backup-test
kubectl -n etcd-backup wait --for=condition=complete job/etcd-backup-test --timeout=600s
kubectl -n etcd-backup logs job/etcd-backup-test -c snapshot
kubectl -n etcd-backup logs job/etcd-backup-test -c upload
```

Check the snapshot information and successful upload, then verify the object in S3 using separate read credentials. Use a unique Job name for repeated tests. Check scheduled execution using `kubectl -n etcd-backup get cronjobs,jobs,pods`.

## Uninstallation

```hcl
etcd_backup_enabled = false
```

```bash
terraform plan
terraform apply
```

Disabling removes the addon namespace and its resources. Existing snapshots in external storage are retained. Avoid disabling during an active backup.
