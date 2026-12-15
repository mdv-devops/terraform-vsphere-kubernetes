[English](README.md) | **Русский**

# cert-manager

[Модуль](../../README.ru.md) · [HA-кластер](../../examples/ha-cluster/README.ru.md)

<a id="overview"></a>
## Описание

Управляет сертификатами через Deployment controller, webhook и cainjector в namespace `cert-manager`. CRD устанавливаются автоматически; Helm startup API check отключён.

Манифесты Helm применяются через Talos inline manifests. Preferred pod anti-affinity не гарантирует размещение реплик на разных узлах.

<a id="requirements"></a>
## Требования

См. [требования модуля](../../README.ru.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Необходим доступ к репозиторию чарта. Версия Kubernetes передаётся при рендеринге чарта; проверяйте совместимость выбранной версии.

OCI-репозиторий чарта: `oci://quay.io/jetstack/charts`.

<a id="configuration"></a>
## Конфигурация

| Переменная | По умолчанию | Описание |
|---|---|---|
| `cert_manager_enabled` | `false` | Включить аддон |
| `cert_manager_helm_version` | `"v1.21.3"` | Версия чарта |
| `cert_manager_replicas` | `2` | Реплики каждого компонента |
| `cert_manager_helm_values` | `{}` | Дополнительные Helm values |

Параметры корневого модуля; см. [variables.tf](../../variables.tf).

<a id="installation"></a>
## Установка

В `terraform.tfvars`:

```hcl
cert_manager_enabled = true
cert_manager_helm_version = "v1.21.3"
cert_manager_replicas = 2
```

```bash
terraform plan
terraform apply
```

<a id="custom-helm-values"></a>
## Дополнительные Helm values

`cert_manager_helm_values` позволяет переопределять реплики и affinity. Namespace, `crds.enabled=true`, `crds.keep=true` и `startupapicheck.enabled=false` принудительно сохраняются.

```hcl
cert_manager_helm_values = {
  resources = {
    requests = { cpu = "100m", memory = "128Mi" }
    limits   = { cpu = "500m", memory = "256Mi" }
  }
}
```

<a id="monitoring"></a>
## Мониторинг

Модуль управляет `prometheus.enabled` и `prometheus.servicemonitor.enabled` через `prometheus_enabled`. Оба параметра включаются вместе с Prometheus и отключаются в противном случае.

Подробнее: [Prometheus](../prometheus/README.ru.md).

При включённом Prometheus проверьте ServiceMonitor и состояние соответствующих targets в Prometheus:

```bash
kubectl -n cert-manager get servicemonitor
```

<a id="verification"></a>
## Проверка

```bash
kubectl -n cert-manager get deployments,pods -o wide
kubectl get crd -o name | grep cert-manager.io
```

Сохраните следующий тест в `test-cm.yaml`:

```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: cert-manager-test
---
apiVersion: cert-manager.io/v1
kind: Issuer
metadata:
  name: selfsigned-issuer
  namespace: cert-manager-test
spec:
  selfSigned: {}
---
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: test-certificate
  namespace: cert-manager-test
spec:
  secretName: test-tls
  dnsNames:
    - test.example.com
  issuerRef:
    name: selfsigned-issuer
    kind: Issuer
    group: cert-manager.io
```

```bash
kubectl apply -f test-cm.yaml
kubectl -n cert-manager-test wait --for=condition=Ready certificate/test-certificate --timeout=120s
kubectl -n cert-manager-test get issuer,certificate,certificaterequest,secret
kubectl delete namespace cert-manager-test
```

<a id="upgrade"></a>
## Обновление

Проверьте совместимость и примечания к релизу, измените `cert_manager_helm_version`, проверьте план и примените. Повторите проверки выше.

```bash
terraform plan
terraform apply
```

<a id="uninstallation"></a>
## Удаление

**Внимание:** отключение удаляет CRD cert-manager и связанные custom resources во всех namespace, несмотря на `crds.keep=true`. Сохраните ресурсы и необходимые TLS Secrets заранее; проверьте последствия для зависимых workloads.

```hcl
cert_manager_enabled = false
```

```bash
terraform plan
terraform apply
```
