[English](README.md) | **Русский**

# Cilium

[Модуль](../../README.ru.md) · [HA-кластер](../../examples/ha-cluster/README.ru.md)

<a id="overview"></a>
## Описание

Cilium — альтернативный CNI для Talos Linux. При его выборе Flannel отключается, а при включённом kube-proxy replacement отключается kube-proxy. Cilium развёртывается в `kube-system` через Talos inline manifests. Hubble, Relay, UI и контроллер Gateway API включены по умолчанию.

<a id="requirements"></a>
## Требования

См. [требования модуля](../../README.ru.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Необходим доступ к репозиторию чарта и совместимые версии Talos, Kubernetes и [Gateway API](../gateway-api/README.ru.md).

<a id="configuration"></a>
## Конфигурация

| Переменная | По умолчанию | Описание |
|---|---|---|
| `cni` | `"flannel"` | Выбор CNI |
| `cilium_helm_version` | `"1.20.5"` | Версия чарта |
| `cilium_operator_replicas` | `2` | Реплики operator |
| `cilium_kube_proxy_replacement` | `true` | Замена kube-proxy |
| `cilium_hubble_enabled` | `true` | Hubble и Relay |
| `cilium_hubble_ui_enabled` | `true` | Hubble UI |
| `cilium_gateway_api_enabled` | `true` | Контроллер Gateway API |
| `cilium_helm_values` | `{}` | Дополнительные Helm values |

Параметры корневого модуля; см. [variables.tf](../../variables.tf). Hubble UI требует Hubble, а контроллер Gateway API требует kube-proxy replacement и включённый L7 proxy.

<a id="installation"></a>
## Установка

До первого развёртывания задайте в `terraform.tfvars`:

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

Для Flannel удалите или закомментируйте секцию CNI в HA-примере до развёртывания.

<a id="custom-helm-values"></a>
## Дополнительные Helm values

Используйте `cilium_helm_values` для настройки ресурсов и метрик. Обязательные настройки интеграции и отдельные параметры модуля имеют приоритет над соответствующими Helm values. ServiceMonitor включайте только при наличии необходимых CRD.

```hcl
cilium_helm_values = {
  resources = {
    requests = { cpu = "100m", memory = "256Mi" }
    limits   = { cpu = "1000m", memory = "1Gi" }
  }
  prometheus = { enabled = true }
  hubble = {
    metrics = {
      enabled           = ["dns", "drop", "tcp", "flow", "icmp", "httpV2"]
      enableOpenMetrics = true
      serviceMonitor    = { enabled = false }
    }
  }
}
```

<a id="verification"></a>
## Проверка

```bash
kubectl get nodes
kubectl -n kube-system get daemonset,deployment,pods -o wide
kubectl -n kube-system exec daemonset/cilium -- cilium-dbg status
kubectl get ciliumnodes
kubectl get gatewayclass
```

Проверьте готовность агентов и operator, состояние Hubble при его включении и Accepted у GatewayClass `cilium` при включённом контроллере. Для доступа к UI:

```bash
kubectl -n kube-system port-forward svc/hubble-ui 12000:80
```

Откройте `http://localhost:12000`.

<a id="upgrade"></a>
## Обновление

Проверьте совместимость и примечания к релизу, измените `cilium_helm_version`, проверьте план и примените. Повторите проверки. Непрерывная доступность не гарантируется.

```bash
terraform plan
terraform apply
```

<a id="uninstallation"></a>
## Удаление

**Смена CNI существующего кластера запрещена.** Для перехода на Flannel выполните [полное удаление кластера](../../examples/ha-cluster/README.ru.md#full-cluster-destruction) с исходным CNI, затем разверните новый кластер.

Отключение только контроллера через `cilium_gateway_api_enabled = false` не удаляет общие Gateway API CRD. Gateway, маршруты и созданные LoadBalancer Services могут остаться, а их статусы — устареть. Трафик через отключённый контроллер перестанет обслуживаться.
