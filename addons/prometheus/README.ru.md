[English](README.md) | **Русский**

# Prometheus

[К основному модулю](../../README.ru.md)

## Описание

Развёртывает kube-prometheus-stack отдельным Terraform Helm release в `monitoring`. Talos управляет namespace, TLS Secret клиента etcd и конфигурацией control-plane; CRD Prometheus Operator управляются отдельно. Helm release ожидает синхронизацию манифестов, использует atomic и ожидает завершения Job. Сертификаты admission webhook создаются чартом без cert-manager; дополнительный post-install/post-upgrade hook устанавливает итоговую политику `Fail`.

## Конфигурация

| Переменная основного модуля | По умолчанию |
|---|---|
| `prometheus_enabled` | `false` |
| `prometheus_helm_version` | `"94.6.0"` |
| `prometheus_helm_values` | `{}` |
| `prometheus_operator_crds_enabled` | `true` |
| `prometheus_operator_crds_version` | `"v0.95.2"` |

Чарт: `oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack`. Release: `prometheus`. Оставляйте отдельно управляемые CRD включёнными и совместимыми с версией чарта.

```hcl
prometheus_enabled = true
prometheus_helm_values = {
  prometheus = {
    prometheusSpec = {
      retention = "15d"
    }
  }
}
```

Grafana по умолчанию отключена. По умолчанию настроено обнаружение ServiceMonitor, PodMonitor, PrometheusRule и ScrapeConfig во всех namespace. Включённые Cilium, cert-manager, MetalLB и Metrics Server интегрируются с мониторингом. Мониторинг kube-proxy зависит от режима CNI. Метрики etcd собираются по TLS с использованием `prometheus-etcd-client`. Namespace мониторинга использует Pod Security уровня privileged; метрики scheduler и controller-manager доступны на всех интерфейсах. Ограничивайте доступ к метрикам control-plane и защищайте Terraform state и TLS-ключи.

## Проверка

```bash
kubectl -n monitoring get pods
kubectl -n monitoring get prometheus,alertmanager
kubectl get servicemonitors -A
kubectl get validatingwebhookconfigurations,mutatingwebhookconfigurations | grep prometheus
```

Проверьте наличие CA bundle и `failurePolicy: Fail` в конфигурациях admission webhook Prometheus. В Prometheus запрос `up == 0` показывает недоступные scrape targets.

## Жизненный цикл

Для обновления измените `prometheus_helm_version` и проверьте план Terraform. Проверяйте совместимость CRD и порядок admission hooks чарта (итоговый hook модуля имеет вес 10). Для удаления release установите `prometheus_enabled = false` и выполните apply. Отдельно управляемые CRD не удаляются Helm. Проверьте оставшиеся ресурсы и хранилища; отключение мониторинга не заменяет резервное копирование. При необходимости настройте постоянное хранилище и резервное копирование через Helm values. Миграция с прежней реализации inline manifests не рассматривается.

Модуль настраивает собственный Helm provider на основе сгенерированных учётных данных кластера; это ограничивает использование `count`, `for_each` и `depends_on` при вызове модуля.
