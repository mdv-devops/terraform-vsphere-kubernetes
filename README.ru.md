[English](README.md) | **Русский**

# terraform-vsphere-kubernetes

Terraform-модуль для развёртывания и управления кластерами Kubernetes на Talos Linux в VMware vSphere.

<a id="table-of-contents"></a>
## Содержание

- [Возможности](#features)
- [Требования](#requirements)
- [Быстрый старт](#quick-start)
- [Примеры](#examples)
- [Дополнения](#addons)
- [Конфигурация](#configuration)
- [Управление кластером](#cluster-management)
- [Безопасность](#security)

<a id="features"></a>
## Возможности

- Автоматическое создание виртуальных машин Talos Linux и инициализация Kubernetes.
- Конфигурации с одним control-plane и высокой доступностью (HA).
- Масштабирование групп control-plane и worker с защищённым выводом узлов из эксплуатации.
- Автоматическое обновление Talos OS и Kubernetes.
- Защищённое полное удаление кластера.
- Статическая сеть, VIP Kubernetes API и настройка IPv6 основного интерфейса.
- Настраиваемые ресурсы VM, CPU Hot Add и Memory Hot Add.
- Flannel или Cilium CNI с защитой от смены после развёртывания.
- Gateway API CRD, интегрированные дополнения и начальное перераспределение Deployment.
- Вывод сгенерированных kubeconfig и talosconfig.

<a id="requirements"></a>
## Требования

- Terraform >= 1.16.0.
- VMware vSphere с существующим шаблоном Talos VM, datacenter, datastore, сетью, resource pool и папкой VM.
- Bash, `talosctl`, `kubectl`, `jq` и GNU-совместимые утилиты (`timeout`, `base64`, `tee`, `paste`, `sort`).
- Сетевой доступ к vCenter, узлам Talos и Kubernetes API.

Требования к провайдерам указаны в [versions.tf](versions.tf).

<a id="quick-start"></a>
## Быстрый старт

```bash
cd examples/ha-cluster
cp terraform.tfvars.example terraform.tfvars
```

Настройте `terraform.tfvars` для своей инфраструктуры, удалите пример присваивания `vsphere_password` и безопасно передайте пароль:

```bash
export TF_VAR_vsphere_password="YOUR_PASSWORD"
terraform init
terraform validate
terraform plan
terraform apply
```

По умолчанию модуль использует Flannel. HA-пример содержит настройки Cilium; для выбора Flannel удалите или закомментируйте секцию CNI до первого развёртывания. Смена CNI существующего кластера не поддерживается.

Экспортируйте конфигурации доступа к кластеру:

```bash
umask 077
terraform output -raw kubeconfig > kubeconfig
terraform output -raw talosconfig > talosconfig
kubectl --kubeconfig kubeconfig get nodes
```

Подробнее в [руководстве по развёртыванию](examples/ha-cluster/README.ru.md#deployment).

<a id="examples"></a>
## Примеры

| Пример | Описание |
|---|---|
| [HA-кластер](examples/ha-cluster/README.ru.md) | Несколько control-plane и worker с VIP API |
| [Один control-plane](examples/single-control-plane/) | Базовая конфигурация (английский) |

<a id="addons"></a>
## Дополнения

| Дополнение | По умолчанию в модуле |
|---|---|
| [Talos CCM](addons/talos-ccm/README.ru.md) | `false` |
| [Metrics Server](addons/metrics-server/README.ru.md) | `true` |
| [cert-manager](addons/cert-manager/README.ru.md) | `false` |
| [MetalLB](addons/metallb/README.ru.md) | `false` |
| [Cilium](addons/cilium/README.ru.md) | При `cni = "cilium"` |
| [Gateway API](addons/gateway-api/README.ru.md) | Всегда |
| [Prometheus](addons/prometheus/README.ru.md) | `false` |

Большинство дополнений управляется через манифесты Talos. Prometheus устанавливается отдельным Terraform Helm release после синхронизации необходимых ресурсов. CRD Prometheus Operator управляются отдельно и по умолчанию включены.

При выборе Cilium модуль может автоматически создать Gateway с выделенным VIP через LB IPAM и L2 Announcements. MetalLB может одновременно обслуживать обычные LoadBalancer Services без класса. Опциональные [JSON Access Logs](addons/cilium/README.ru.md#gateway-access-logs) включаются через `cilium_gateway_access_logs_enabled` (по умолчанию `false`). Подробнее: [Cilium Gateway API](addons/cilium/README.ru.md#gateway-api).

<a id="configuration"></a>
## Конфигурация

- [Группы узлов](examples/ha-cluster/README.ru.md#nodepools)
- [Сеть](examples/ha-cluster/README.ru.md#networking)
- [Дополнения Kubernetes](examples/ha-cluster/README.ru.md#kubernetes-addons)
- [Настройка жизненного цикла](examples/ha-cluster/README.ru.md#lifecycle-configuration)

Все входные параметры модуля описаны в [variables.tf](variables.tf), выходные — в [outputs.tf](outputs.tf).

<a id="cluster-management"></a>
## Управление кластером

- [Масштабирование кластера](examples/ha-cluster/README.ru.md#cluster-scaling)
- [Обновление Talos OS](examples/ha-cluster/README.ru.md#talos-os-upgrades)
- [Обновление Kubernetes](examples/ha-cluster/README.ru.md#kubernetes-upgrades)
- [Полное удаление кластера](examples/ha-cluster/README.ru.md#full-cluster-destruction)

Проверяйте каждый план Terraform перед применением. Для полного удаления кластера необходимо явно отключить защиту от удаления и применить это изменение до запуска destroy.

<a id="security"></a>
## Безопасность

- Защищайте Terraform state, сохранённые планы, сгенерированные учётные данные и свойства конфигурации VM в vSphere.
- Используйте защищённый backend для state и передавайте учётные данные через переменные окружения или менеджер секретов.
- Не добавляйте в Git локальные файлы переменных, state, планы, kubeconfig, talosconfig и служебные файлы lifecycle.
- В production используйте проверяемые TLS-сертификаты vCenter.

Пометка значений Terraform как sensitive сама по себе не шифрует их.
