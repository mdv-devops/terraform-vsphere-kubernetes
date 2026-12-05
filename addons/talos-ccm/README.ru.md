[English](README.md) | **Русский**

# Talos CCM

[Модуль](../../README.ru.md) · [HA-кластер](../../examples/ha-cluster/README.ru.md)

<a id="overview"></a>
## Описание

Одобряет serving CSR kubelet через `node-csr-approval`; `cloud-node` отключён. Включает `serverTLSBootstrap` kubelet и размещает CCM на control-plane в `kube-system`.

Манифесты Helm применяются через Talos inline manifests. Preferred pod anti-affinity не гарантирует размещение реплик на разных узлах.

<a id="requirements"></a>
## Требования

См. [требования модуля](../../README.ru.md#requirements). Terraform >= 1.16.0, Helm provider ~> 3.0. Необходим доступ к репозиторию чарта.

<a id="configuration"></a>
## Конфигурация

| Переменная | По умолчанию | Описание |
|---|---|---|
| `talos_ccm_enabled` | `false` | Включить аддон |
| `talos_ccm_helm_version` | `"0.5.8"` | Версия чарта |
| `talos_ccm_replicas` | `2` | Количество реплик |

Параметры корневого модуля; см. [variables.tf](../../variables.tf). HA-пример включает CCM.

<a id="installation"></a>
## Установка

В `terraform.tfvars`:

```hcl
talos_ccm_enabled = true
talos_ccm_helm_version = "0.5.8"
talos_ccm_replicas = 2
```

```bash
terraform plan
terraform apply
```

<a id="custom-helm-values"></a>
## Дополнительные Helm values

Дополнительные Helm values не предоставляются модулем.

<a id="verification"></a>
## Проверка

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=talos-cloud-controller-manager -o wide
kubectl get csr
kubectl -n kube-system get lease cloud-controller-manager-talos
```

Serving CSR должны получить `Approved,Issued`. Для проверки TLS требуется OpenSSL. Замените IP на адреса своих узлов; ожидается `Verify return code: 0 (ok)`.

```bash
kubectl config view --raw --minify --flatten -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > kubernetes-ca.crt
for ip in 192.168.43.{10..15}; do echo "=== $ip ==="; openssl s_client -connect "$ip:10250" -CAfile kubernetes-ca.crt -verify_ip "$ip" -verify_return_error </dev/null 2>&1 | grep -Ei 'verification|verify return code|verify error'; done
```

После scale-out проверьте CSR, сертификаты и метрики новых узлов.

<a id="upgrade"></a>
## Обновление

Проверьте совместимость и примечания к релизу, измените `talos_ccm_helm_version`, проверьте план и примените. Повторите проверки выше.

```bash
terraform plan
terraform apply
```

<a id="uninstallation"></a>
## Удаление

Отключение удаляет inline-манифест; проверьте оставшиеся ресурсы и при необходимости выполните явную очистку. Автоматическое одобрение serving CSR прекращается, а Metrics Server переходит на режим без проверки TLS.

```hcl
talos_ccm_enabled = false
```

```bash
terraform plan
terraform apply
```
