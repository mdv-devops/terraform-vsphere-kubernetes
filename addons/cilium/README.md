**English** | [Русский](README.ru.md)

# Cilium

[Module](../../README.md) · [HA cluster](../../examples/ha-cluster/README.md)

## Overview

Cilium is an alternative CNI for Talos Linux. Selecting Cilium disables Flannel; enabling kube-proxy replacement also disables kube-proxy. Cilium runs in `kube-system` and is deployed through Talos inline manifests. Hubble, Relay, UI and the Gateway API controller are enabled by default.

## Requirements

See [module requirements](../../README.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Chart repository access and compatible Talos, Kubernetes and [Gateway API](../gateway-api/README.md) versions are required.

OCI chart repository: `oci://quay.io/cilium/charts`.

## Configuration

| Variable | Default | Description |
|---|---|---|
| `cni` | `"flannel"` | Select CNI |
| `cilium_helm_version` | `"1.20.5"` | Chart version |
| `cilium_operator_replicas` | `2` | Operator replicas |
| `cilium_kube_proxy_replacement` | `true` | Replace kube-proxy |
| `cilium_hubble_enabled` | `true` | Hubble and Relay |
| `cilium_hubble_ui_enabled` | `true` | Hubble UI |
| `cilium_gateway_api_enabled` | `true` | Gateway API controller |
| `cilium_gateway_access_logs_enabled` | `false` | JSON access logs in Envoy stdout |
| `cilium_load_balancer_ip_pools` | `{}` | VIP pools for Cilium Gateway |
| `cilium_helm_values` | `{}` | Additional Helm values |

Root module inputs; see [variables.tf](../../variables.tf). Hubble UI requires Hubble. The Gateway API controller requires kube-proxy replacement and an enabled L7 proxy.

## Installation

Before initial deployment, set the following in `terraform.tfvars`:

```hcl
cni                           = "cilium"
cilium_helm_version           = "1.20.5"
cilium_operator_replicas      = 2
cilium_kube_proxy_replacement = true
cilium_hubble_enabled         = true
cilium_hubble_ui_enabled      = true
cilium_gateway_api_enabled    = true
cilium_helm_values            = {}
```

```bash
terraform plan
terraform apply
```

To use Flannel, remove or comment out the CNI section of the HA example before deployment.

## Gateway API

With `cni = "cilium"`, `cilium_gateway_api_enabled = true` and a non-empty `cilium_load_balancer_ip_pools`, the module bootstraps Cilium LB IPAM pools, the `gateway-l2` policy, GatewayClass `cilium-l2`, configuration `cilium-l2-config` in `kube-system`, and Gateway `main-gateway` in `cilium-gateway`. L2 announcements use nodes without the control-plane label.

Example `terraform.tfvars` (replace the range with unused addresses on your network):

```hcl
cilium_load_balancer_ip_pools = {
  gateway-pool = {
    blocks = [{ start = "192.168.43.241", stop = "192.168.43.250" }]
    service_selector = {
      matchLabels = { gateway-lb = "cilium" }
    }
  }
}
```

The Gateway starts with an HTTP listener on port 80. HTTPRoutes are allowed from all namespaces; ListenerSets are allowed only from the Gateway namespace. For HTTPS, create a TLS Secret and ListenerSet in `cilium-gateway`, then attach an HTTPRoute to the corresponding listener. Application Services can remain ClusterIP.

### Gateway Access Logs

Enable JSON access logs in `terraform.tfvars`:

```hcl
cilium_gateway_access_logs_enabled = true
```

Access logs are disabled by default (`false`). This setting applies to the module-managed GatewayClassConfig `cilium-l2-config` through `spec.telemetry.accessLogs` and requires Gateway API enabled and a non-empty VIP pool. The JSON format is fixed by the module. HTTP and TLS-terminated HTTPS logs include timestamp, method, host, path, protocol, status, duration (ms), client IP, upstream and response flags.

```bash
kubectl -n kube-system logs -l k8s-app=cilium-envoy --prefix=true --tail=100
```

Be aware that the path may contain sensitive query parameters.

### Coexistence with MetalLB

The module sets `defaultLBServiceIPAM = "none"`: Cilium LB IPAM ignores Services without a `loadBalancerClass`. The Gateway uses `io.cilium/l2-announcer`, the `gateway-lb: cilium` label, `externalTrafficPolicy: Cluster` and disabled NodePort allocation. When enabled, MetalLB handles ordinary LoadBalancer Services without a class. IP ranges must not overlap. Without a suitable load balancer, an unclassified Service will not automatically receive a VIP.

Verification:

```bash
kubectl get ciliumloadbalancerippools
kubectl get ciliuml2announcementpolicies
kubectl get gatewayclass
kubectl -n cilium-gateway get gateway,svc
kubectl -n kube-system get lease | grep cilium-l2announce
kubectl -n kube-system get cm cilium-config -o yaml | grep default-lb-service-ipam
```

Check Gateway Accepted and Programmed conditions, VIP allocation and the `none` value in the ConfigMap. After an update, ensure the operator has picked up the setting.

## Custom Helm Values

Use `cilium_helm_values` to configure resources and metrics. Required integration settings and dedicated module inputs take precedence over corresponding Helm values.

```hcl
cilium_helm_values = {
  resources = {
    requests = { cpu = "100m", memory = "256Mi" }
    limits   = { cpu = "1000m", memory = "1Gi" }
  }
  hubble = {
    metrics = {
      enabled           = ["dns", "drop", "tcp", "flow", "icmp", "httpV2"]
      enableOpenMetrics = true
    }
  }
}
```

## Monitoring

The module controls metrics and ServiceMonitor resources for Cilium agents, Envoy and the operator through `prometheus_enabled`. Hubble metrics ServiceMonitor and Relay monitoring additionally require `cilium_hubble_enabled = true`. Configure the desired Hubble metric families through `cilium_helm_values`; the module controls the monitoring integration flags.

See [Prometheus](../prometheus/README.md).

With Prometheus enabled, verify ServiceMonitor resources and the corresponding targets in Prometheus:

```bash
kubectl -n kube-system get servicemonitor
```

## Verification

```bash
kubectl get nodes
kubectl -n kube-system get daemonset,deployment,pods -o wide
kubectl -n kube-system exec daemonset/cilium -- cilium-dbg status
kubectl get ciliumnodes
kubectl get gatewayclass
```

Check agent and operator readiness, Hubble status when enabled, and the `Accepted` condition of GatewayClass `cilium` when the controller is enabled. To access the UI:

```bash
kubectl -n kube-system port-forward svc/hubble-ui 12000:80
```

Open `http://localhost:12000`.

## Upgrade

Check compatibility and release notes, change `cilium_helm_version`, review the plan and apply. Repeat verification. Uninterrupted availability is not guaranteed.

```bash
terraform plan
terraform apply
```

## Uninstallation

**Changing the CNI of an existing cluster is prohibited.** To switch to Flannel, perform [full cluster destruction](../../examples/ha-cluster/README.md#full-cluster-destruction) using the original CNI, then deploy a new cluster.

Disabling only the controller with `cilium_gateway_api_enabled = false` does not remove the shared Gateway API CRDs. Gateways, routes and generated LoadBalancer Services may remain, and their statuses may become stale. Traffic through the disabled controller will no longer be served.
