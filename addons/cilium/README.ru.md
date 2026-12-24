[English](README.md) | **Русский**

# Cilium

[Модуль](../../README.ru.md) · [HA-кластер](../../examples/ha-cluster/README.ru.md)

<a id="overview"></a>
## Описание

Cilium — альтернативный CNI для Talos Linux. При его выборе Flannel отключается, а при включённом kube-proxy replacement отключается kube-proxy. Cilium развёртывается в `kube-system` через Talos inline manifests. Hubble, Relay, UI и контроллер Gateway API включены по умолчанию.

<a id="requirements"></a>
## Требования

См. [требования модуля](../../README.ru.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Необходим доступ к репозиторию чарта и совместимые версии Talos, Kubernetes и [Gateway API](../gateway-api/README.ru.md).

OCI-репозиторий чарта: `oci://quay.io/cilium/charts`.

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
| `cilium_gateway_access_logs_enabled` | `false` | JSON Access Logs в stdout Envoy |
| `cilium_load_balancer_ip_pools` | `{}` | Пулы VIP для Cilium Gateway |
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

<a id="gateway-api"></a>
## Gateway API и L2 Announcements

При `cni = "cilium"`, `cilium_gateway_api_enabled = true` и непустом `cilium_load_balancer_ip_pools` модуль автоматически создаёт пулы Cilium LB IPAM, политику `gateway-l2`, GatewayClass `cilium-l2`, конфигурацию `cilium-l2-config` в `kube-system` и Gateway `main-gateway` в `cilium-gateway`. L2-анонсирование выполняется на узлах без метки control-plane.

Пример `terraform.tfvars` (замените диапазон на свободные адреса вашей сети):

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

Gateway создаётся с HTTP listener на порту 80. HTTPRoute разрешены из всех namespace; ListenerSet — только из namespace Gateway. Для HTTPS создайте TLS Secret и ListenerSet в `cilium-gateway`, затем привяжите HTTPRoute к соответствующему listener. Приложения могут оставаться ClusterIP.

<a id="gateway-access-logs"></a>
### Access Logs Gateway

Для включения JSON Access Logs задайте в `terraform.tfvars`:

```hcl
cilium_gateway_access_logs_enabled = true
```

По умолчанию логирование выключено (`false`). Настройка применяется к создаваемому модулем GatewayClassConfig `cilium-l2-config` через `spec.telemetry.accessLogs` и требует включённого Gateway API и непустого пула VIP. Формат JSON фиксирован в модуле. Логи HTTP и HTTPS с TLS termination содержат время, метод, host, path, протокол, статус, длительность (мс), IP клиента, upstream и response flags.

```bash
kubectl -n kube-system logs -l k8s-app=cilium-envoy --prefix=true --tail=100
```

Учитывайте, что path может содержать чувствительные query-параметры.

### Совместная работа с MetalLB

Модуль устанавливает `defaultLBServiceIPAM = "none"`: Cilium LB IPAM не обрабатывает сервисы без `loadBalancerClass`. Gateway использует `io.cilium/l2-announcer`, метку `gateway-lb: cilium`, `externalTrafficPolicy: Cluster` и отключённое выделение NodePort. MetalLB при включении обслуживает обычные LoadBalancer Services без класса. Диапазоны IP не должны пересекаться. Без подходящего балансировщика сервис без класса не получит VIP автоматически.

Проверка:

```bash
kubectl get ciliumloadbalancerippools
kubectl get ciliuml2announcementpolicies
kubectl get gatewayclass
kubectl -n cilium-gateway get gateway,svc
kubectl -n kube-system get lease | grep cilium-l2announce
kubectl -n kube-system get cm cilium-config -o yaml | grep default-lb-service-ipam
```

Проверьте Accepted и Programmed у Gateway, назначение VIP и значение `none` в ConfigMap. После обновления убедитесь, что operator применил настройку.

<a id="custom-helm-values"></a>
## Дополнительные Helm values

Используйте `cilium_helm_values` для настройки ресурсов и метрик. Обязательные настройки интеграции и отдельные параметры модуля имеют приоритет над соответствующими Helm values.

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

<a id="monitoring"></a>
## Мониторинг

Модуль управляет метриками и ресурсами ServiceMonitor для агентов Cilium, Envoy и operator через `prometheus_enabled`. ServiceMonitor метрик Hubble и мониторинг Relay дополнительно требуют `cilium_hubble_enabled = true`. Набор метрик Hubble задаётся через `cilium_helm_values`; параметры интеграции мониторинга управляются модулем.

Подробнее: [Prometheus](../prometheus/README.ru.md).

При включённом Prometheus проверьте ServiceMonitor и состояние соответствующих targets в Prometheus:

```bash
kubectl -n kube-system get servicemonitor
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
