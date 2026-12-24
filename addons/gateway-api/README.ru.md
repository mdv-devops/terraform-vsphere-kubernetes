[English](README.md) | **Русский**

# Kubernetes Gateway API

[Модуль](../../README.ru.md) · [HA-кластер](../../examples/ha-cluster/README.ru.md)

<a id="overview"></a>
## Описание

Gateway API CRD устанавливаются всегда, независимо от выбранного CNI. Модуль использует официальный Standard bundle через Talos inline manifests. При Cilium встроенный контроллер включён по умолчанию; при Flannel контроллер необходимо установить отдельно, если требуется маршрутизация через Gateway API.

<a id="requirements"></a>
## Требования

См. [требования модуля](../../README.ru.md#requirements). Terraform >= 1.16.0, HTTP provider ~> 3.0. Необходим доступ к GitHub Releases и совместимые версии Kubernetes и выбранного контроллера.

<a id="configuration"></a>
## Конфигурация

| Переменная | По умолчанию | Описание |
|---|---|---|
| `gateway_api_version` | `"v1.6.3"` | Версия Gateway API CRD |

Версия задаётся в формате `vX.Y.Z`. Отдельного параметра отключения CRD нет. Настройки контроллера Cilium описаны в [Cilium](../cilium/README.ru.md).

<a id="installation"></a>
## Установка

CRD устанавливаются автоматически. При необходимости задайте версию:

```hcl
gateway_api_version = "v1.6.3"
```

```bash
terraform plan
terraform apply
```

<a id="verification"></a>
## Проверка

```bash
kubectl get crd -o name | grep gateway.networking.k8s.io
kubectl get validatingadmissionpolicy,validatingadmissionpolicybinding
kubectl get gatewayclass
kubectl get gateway,httproute -A
```

При Flannel без отдельного контроллера список GatewayClass может быть пуст. Наличие CRD само по себе не обеспечивает маршрутизацию трафика.

<a id="upgrade"></a>
## Обновление

Проверьте совместимость Kubernetes и контроллера, примечания к релизу Gateway API и сохраните custom resources. Измените `gateway_api_version`, проверьте план и примените. Повторите проверки. Не понижайте версию без проверки совместимости хранимых версий CRD.

```bash
terraform plan
terraform apply
```
