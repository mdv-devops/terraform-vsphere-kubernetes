[English](README.md) | **Русский**

# MetalLB

[Модуль](../../README.ru.md) · [HA-кластер](../../examples/ha-cluster/README.ru.md)

<a id="overview"></a>
## Описание

Предоставляет внешние IP-адреса для сервисов Kubernetes LoadBalancer. Controller и speaker работают в `metallb-system`. По умолчанию используется native Layer 2, FRR-K8s отключён. CRD устанавливаются автоматически. Для speaker в namespace MetalLB используются настройки Pod Security уровня privileged. Манифесты Helm и необязательная конфигурация адресов управляются через Talos inline manifests.

<a id="requirements"></a>
## Требования

См. [требования модуля](../../README.ru.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Необходим доступ к репозиторию чарта и совместимая версия Kubernetes. Зарезервируйте свободные адреса вне DHCP, адресов узлов и VIP API. Сеть должна разрешать L2-анонсы.

<a id="configuration"></a>
## Конфигурация

| Переменная | По умолчанию | Описание |
|---|---|---|
| `metallb_enabled` | `false` | Включить аддон |
| `metallb_helm_version` | `"0.16.2"` | Версия чарта |
| `metallb_helm_values` | `{}` | Дополнительные Helm values |
| `metallb_ip_address_pools` | `{}` | Именованные пулы IP |
| `metallb_l2_advertisements` | `{}` | Именованные L2-анонсы |

Параметры корневого модуля; см. [variables.tf](../../variables.tf). Для пула обязателен `addresses` (CIDR или диапазоны IP); `auto_assign` по умолчанию `true`, `avoid_buggy_ips` — `false`. Для анонсов доступны `ip_address_pools`, `interfaces` и `node_selectors` (селекторы Kubernetes с `matchLabels` и `matchExpressions`). По умолчанию все три списка пусты. Пустой список пулов выбирает все пулы; именованные пулы должны быть определены в карте Terraform. Пустые карты не создают ресурсы конфигурации.

<a id="installation"></a>
## Установка

В `terraform.tfvars` адаптируйте адреса примера к своей сети:

```hcl
metallb_enabled      = true
metallb_helm_version = "0.16.2"
metallb_helm_values  = {}

metallb_ip_address_pools = {
  default-pool = {
    addresses       = ["192.168.43.230-192.168.43.240"]
    auto_assign     = true
    avoid_buggy_ips = false
  }
}

metallb_l2_advertisements = {
  default-l2 = {
    ip_address_pools = ["default-pool"]
  }
}
```

```bash
terraform plan
terraform apply
```

<a id="custom-helm-values"></a>
## Дополнительные Helm values

Используйте `metallb_helm_values` для переопределения настроек чарта, например ресурсов контейнеров. Установка CRD обязательна.

```hcl
metallb_helm_values = {
  controller = {
    resources = {
      requests = { cpu = "100m", memory = "128Mi" }
      limits   = { cpu = "500m", memory = "256Mi" }
    }
  }
  speaker = {
    resources = {
      requests = { cpu = "100m", memory = "128Mi" }
      limits   = { cpu = "500m", memory = "256Mi" }
    }
  }
}
```

<a id="monitoring"></a>
## Мониторинг

При `prometheus_enabled = true` модуль включает ServiceMonitor и настраивает RBAC для ServiceAccount Prometheus. PodMonitor, аннотации scrape и встроенный PrometheusRule чарта отключены модулем.

Подробнее: [Prometheus](../prometheus/README.ru.md).

При включённом Prometheus проверьте ServiceMonitor и состояние соответствующих targets в Prometheus:

```bash
kubectl -n metallb-system get servicemonitor
```

<a id="verification"></a>
## Проверка

```bash
kubectl -n metallb-system get deployment,daemonset,pods -o wide
kubectl -n metallb-system get ipaddresspools,l2advertisements,configurationstates
kubectl get svc -A
```

Проверьте готовность controller и speaker, ожидаемые пулы и анонсы, статус конфигурации `Valid`. Для существующего LoadBalancer Service проверьте назначенный внешний IP и доступность.

<a id="upgrade"></a>
## Обновление

Проверьте совместимость и примечания к релизу, измените `metallb_helm_version`, проверьте план и примените. Повторите проверки. Непрерывная доступность сервисов не гарантируется.

```bash
terraform plan
terraform apply
```

<a id="uninstallation"></a>
## Удаление

**Внимание:** отключение удаляет манифесты MetalLB, включая CRD и связанные custom resources. Сервисы LoadBalancer могут потерять внешние IP и доступность. Сохраните конфигурацию и оцените последствия для зависимых workloads.

```hcl
metallb_enabled = false
```

```bash
terraform plan
terraform apply
```
