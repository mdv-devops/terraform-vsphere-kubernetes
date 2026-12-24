[English](README.md) | **Русский**

# Metrics Server

[Модуль](../../README.ru.md) · [HA-кластер](../../examples/ha-cluster/README.ru.md)

<a id="overview"></a>
## Описание

Предоставляет метрики ресурсов для `kubectl top` и автомасштабирования в `kube-system`. Без Talos CCM проверка сертификатов kubelet отключена через `--kubelet-insecure-tls`; при включении CCM проверка включается.

Манифесты Helm применяются через Talos inline manifests. Preferred pod anti-affinity не гарантирует размещение реплик на разных узлах.

<a id="requirements"></a>
## Требования

См. [требования модуля](../../README.ru.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Необходим доступ к репозиторию чарта.

<a id="configuration"></a>
## Конфигурация

| Переменная | По умолчанию | Описание |
|---|---|---|
| `metrics_server_enabled` | `true` | Включить аддон |
| `metrics_server_helm_version` | `"3.14.0"` | Версия чарта |
| `metrics_server_replicas` | `2` | Количество реплик |

Параметры корневого модуля; см. [variables.tf](../../variables.tf).

<a id="installation"></a>
## Установка

В `terraform.tfvars`:

```hcl
metrics_server_enabled = true
metrics_server_helm_version = "3.14.0"
metrics_server_replicas = 2
```

```bash
terraform plan
terraform apply
```

<a id="custom-helm-values"></a>
## Дополнительные Helm values

Корневой модуль не предоставляет дополнительные Helm values. В дочернем модуле доступен `helm_values`; итоговый `args` определяется `kubelet_insecure_tls`.

<a id="monitoring"></a>
## Мониторинг

При `prometheus_enabled = true` модуль включает endpoint мониторинга Metrics Server и ServiceMonitor. Мониторинг Prometheus не заменяет API метрик ресурсов, используемый `kubectl top` и HPA.

Подробнее: [Prometheus](../prometheus/README.ru.md).

При включённом Prometheus проверьте ServiceMonitor и состояние соответствующих targets в Prometheus:

```bash
kubectl -n kube-system get servicemonitor
```

<a id="verification"></a>
## Проверка

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=metrics-server -o wide
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
kubectl top pods -A
```

<a id="upgrade"></a>
## Обновление

Проверьте совместимость и примечания к релизу, измените `metrics_server_helm_version`, проверьте план и примените. Повторите проверки выше.

```bash
terraform plan
terraform apply
```

<a id="uninstallation"></a>
## Удаление

Отключение удаляет inline-манифест; проверьте оставшиеся ресурсы и при необходимости выполните явную очистку. `kubectl top` и потребители resource metrics могут перестать работать.

```hcl
metrics_server_enabled = false
```

```bash
terraform plan
terraform apply
```
