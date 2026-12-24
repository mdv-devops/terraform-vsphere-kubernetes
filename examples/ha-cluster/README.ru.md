[English](README.md) | **Русский**

# Пример HA-кластера

Развёртывание и управление высокодоступным кластером Kubernetes на Talos Linux в VMware vSphere с помощью [terraform-vsphere-kubernetes](../../README.ru.md).

<a id="table-of-contents"></a>
## Содержание

- [Предварительные требования](#prerequisites)
- [Подготовка vSphere](#vsphere-preparation)
- [Развёртывание](#deployment)
- [Доступ к кластеру](#accessing-the-cluster)
- [Группы узлов](#nodepools)
- [Сеть](#networking)
- [Дополнения Kubernetes](#kubernetes-addons)
- [Настройка жизненного цикла](#lifecycle-configuration)
- [Начальное перераспределение Deployment](#initial-deployment-rebalance)
- [Масштабирование кластера](#cluster-scaling)
- [Обновление Talos OS](#talos-os-upgrades)
- [Обновление Kubernetes](#kubernetes-upgrades)
- [Полное удаление кластера](#full-cluster-destruction)
- [Полезные команды](#useful-commands)
- [Важные замечания](#important-notes)

<a id="prerequisites"></a>
## Предварительные требования

См. [требования модуля](../../README.ru.md#requirements). Для необязательной проверки сертификатов kubelet дополнительно требуется OpenSSL.

<a id="vsphere-preparation"></a>
## Подготовка vSphere

Подготовьте существующий шаблон Talos VM, datacenter, datastore, сеть, resource pool и папку VM. Укажите `vsphere_server`, `vsphere_user`, `vsphere_datacenter`, `vsphere_datastore`, `vsphere_network`, `vsphere_resource_pool`, `vsphere_folder` и `talos_template_name` в конфигурации примера. По умолчанию `bash_interpreter` имеет значение `bash`. Если Bash недоступен в PATH или требуется использовать конкретную установку Bash, укажите полный путь к исполняемому файлу через `bash_interpreter`.

<a id="deployment"></a>
## Развёртывание

Выполняйте команды из `examples/ha-cluster`.

```bash
cp terraform.tfvars.example terraform.tfvars
```

В `terraform.tfvars` настройте ресурсы vSphere, шаблон Talos, имя кластера, группы узлов, сеть, версии и дополнения. Полная конфигурация приведена в [terraform.tfvars.example](terraform.tfvars.example).

Удалите пример присваивания `vsphere_password` из `terraform.tfvars` и безопасно передайте пароль:

```bash
export TF_VAR_vsphere_password="YOUR_PASSWORD"
terraform init
terraform validate
terraform plan
terraform apply
```

Проверьте план перед подтверждением apply. Если провайдер в примере использует `allow_unverified_ssl = true`, применяйте это только в доверенной лабораторной среде; в production настройте проверку TLS.

<a id="accessing-the-cluster"></a>
## Доступ к кластеру

```bash
umask 077
terraform output -raw kubeconfig > kubeconfig
terraform output -raw talosconfig > talosconfig
export KUBECONFIG="$PWD/kubeconfig"
export TALOSCONFIG="$PWD/talosconfig"
kubectl get nodes -o wide
kubectl get pods -A
```

Пример проверки здоровья кластера с тремя control-plane и тремя worker:

```bash
talosctl --endpoints 192.168.43.10 --nodes 192.168.43.10 health --control-plane-nodes 192.168.43.10,192.168.43.11,192.168.43.12 --worker-nodes 192.168.43.13,192.168.43.14,192.168.43.15 --wait-timeout 2m
```

Замените адреса и явные списки узлов в соответствии с текущей топологией.

<a id="nodepools"></a>
## Группы узлов

Настройте `control_plane_nodepools` и `worker_nodepools` в `terraform.tfvars`. Каждая группа содержит параметры CPU и Memory Hot Add и карту узлов. Для каждого узла задаются CPU, память, размер диска, статический IP, шлюз и DNS-серверы.

Имена VM формируются по шаблону `<cluster-name>-<node-name>`, например `talos-kubernetes-control-plane-1` или `talos-kubernetes-worker-1`.

<a id="networking"></a>
## Сеть

Настройте статические IP, шлюзы, DNS и NTP для своей инфраструктуры. VIP Kubernetes API (`control_plane_vip`) должен быть свободен и доступен в выбранной сети. Для доступа к Talos API используйте реальные адреса control-plane, а не Kubernetes VIP.

По умолчанию модуль использует Flannel (`cni = "flannel"`). В `terraform.tfvars.example` приведена готовая конфигурация Cilium (`cni = "cilium"`). Для использования Flannel удалите или закомментируйте всю секцию CNI до первого развёртывания.

**Смена CNI после развёртывания запрещена.** Для выбора другого CNI полностью удалите кластер с исходной конфигурацией CNI, затем создайте новый.

При выборе Cilium по умолчанию включены kube-proxy replacement, Hubble, Hubble Relay, Hubble UI и Gateway API controller. Подробнее: [Cilium](../../addons/cilium/README.ru.md).

Gateway API CRD устанавливаются независимо от CNI. При Flannel контроллер Gateway API устанавливается отдельно, если он необходим. Подробнее: [Gateway API](../../addons/gateway-api/README.ru.md).

```hcl
ipv6_enabled = false
```

Этот параметр отключает IPv6 только на настроенном основном сетевом интерфейсе Talos. Loopback и внутренние интерфейсы сохраняют поддержку IPv6. Значение по умолчанию — `true`. Параметр не настраивает dual-stack Kubernetes.

<a id="kubernetes-addons"></a>
## Дополнения Kubernetes

Большинство дополнений управляется через манифесты Talos. Prometheus устанавливается отдельным Terraform Helm release после синхронизации необходимых ресурсов. CRD Prometheus Operator управляются отдельно и по умолчанию включены. Настройка выполняется в `terraform.tfvars`.

| Дополнение | В HA-примере |
|---|---|
| [Talos CCM](../../addons/talos-ccm/README.ru.md) | `true` |
| [Metrics Server](../../addons/metrics-server/README.ru.md) | `true` |
| [cert-manager](../../addons/cert-manager/README.ru.md) | `false` |
| [MetalLB](../../addons/metallb/README.ru.md) | `false` |
| [Cilium](../../addons/cilium/README.ru.md) | `cni = "cilium"` |
| [Gateway API](../../addons/gateway-api/README.ru.md) | Всегда |
| [Prometheus](../../addons/prometheus/README.ru.md) | `false` |

Для включения мониторинга добавьте в `terraform.tfvars`:

```hcl
prometheus_enabled = true
prometheus_helm_version = "94.6.0"
```

Проверьте план и выполните apply. Дополнительные параметры чарта задаются через `prometheus_helm_values`. Grafana по умолчанию отключена. Подробнее: [Prometheus](../../addons/prometheus/README.ru.md).

<a id="lifecycle-configuration"></a>
## Настройка жизненного цикла

| Переменная | По умолчанию | Описание |
|---|---|---|
| `cluster_destroy_guard` | `true` | Защита последнего участника etcd и сохранение обычных проверок при удалении узлов |
| `node_drain_delete_emptydir_data_guard` | `true` | Защита локальных данных `emptyDir` при drain |

Оставляйте `cluster_destroy_guard = true` при обычной эксплуатации. Устанавливайте `false` только для намеренного полного удаления кластера.

Значение `node_drain_delete_emptydir_data_guard = false` разрешает drain удалять локальные данные `emptyDir`. Эти данные теряются безвозвратно. При обычном scale-in ограничения PodDisruptionBudget продолжают действовать.

Применяйте изменения защитных параметров отдельно до удаления узлов: destroy-time hooks используют конфигурацию, сохранённую в Terraform state.

<a id="initial-deployment-rebalance"></a>
## Начальное перераспределение Deployment

После bootstrap, синхронизации манифестов и установки Prometheus (если включён) модуль ожидает Ready всех ожидаемых узлов и последовательно перезапускает Deployment с двумя и более репликами во всех namespace. Каждый rollout должен завершиться до начала следующего; в конце выполняется Talos health. DaemonSet, StatefulSet, Job и static pods не перезапускаются.

| Переменная | По умолчанию | Описание |
|---|---|---|
| `rebalance_addons_enabled` | `true` | Включить начальное перераспределение |
| `rebalance_addons_timeout` | `"300s"` | Тайм-аут каждого ожидания rollout status; положительное число секунд с суффиксом `s` |

Размещение выполняется по принципу best effort и зависит от ограничений планировщика и affinity. Это не постоянная балансировка. Обычный apply и изменение конфигурации аддона не вызывают повторного запуска. Создание или замена ресурса rebalance в существующем кластере может перезапустить и пользовательские Deployment. Ошибка rollout прерывает apply; перед повтором проверьте `kubernetes-rebalance-addons.log`.

<a id="cluster-scaling"></a>
## Масштабирование кластера

Измените определения узлов в `terraform.tfvars`, проверьте план и примените его:

```bash
terraform plan
terraform apply
```

<a id="scale-out"></a>
### Добавление узлов

Добавьте узлы в нужную группу. Новые VM присоединяются к кластеру и приводятся к заданным версиям Talos и Kubernetes.

<a id="scale-in"></a>
### Удаление узлов

Удалите узлы из нужной группы. Модуль выполняет drain, корректно выводит удаляемых участников etcd, где применимо, выключает узлы перед удалением VM, очищает устаревшие объекты Node в Kubernetes и проверяет здоровье оставшегося кластера. Worker удаляются раньше control-plane.

Оставляйте защиту от полного удаления включённой. Если drain заблокирован, устраните ограничения workloads перед повторной попыткой. После ошибки проверьте состояние узлов и сохранённые журналы.

Кластер etcd из двух участников не выдерживает отказа ни одного из них; один участник не обеспечивает резервирования. Сохраняйте кворум и достаточную ёмкость для workloads. Не совмещайте изменения топологии с обновлением версий.

После масштабирования проверьте готовность узлов и состав etcd:

```bash
kubectl get nodes -o wide
talosctl --nodes 192.168.43.10 etcd members
terraform plan
```

Повторите проверку здоровья с обновлёнными списками узлов.

<a id="talos-os-upgrades"></a>
## Обновление Talos OS

Измените `talos_version` в `terraform.tfvars`:

```bash
terraform plan
terraform apply
```

Control-plane обновляются последовательно, затем worker. Узлы с целевой версией пропускаются. Модуль проверяет готовность узлов и здоровье кластера.

<a id="kubernetes-upgrades"></a>
## Обновление Kubernetes

Измените `kubernetes_version` в `terraform.tfvars`:

```bash
terraform plan
terraform apply
```

Модуль использует `talosctl upgrade-k8s` и при необходимости синхронизирует манифесты. Версии Talos и Kubernetes можно изменить за один apply: сначала выполняется обновление Talos, затем Kubernetes.

Перед любым обновлением проверьте совместимость версий, здоровье кластера и наличие резервных копий. Автоматическое понижение версий не поддерживается. Непрерывная доступность API не гарантируется.

<a id="full-cluster-destruction"></a>
## Полное удаление кластера

**Операция безвозвратно удаляет кластер и его VM. Предварительно сохраните необходимые данные.**

1. Не меняя определения групп узлов, установите в `terraform.tfvars`:

   ```hcl
   cluster_destroy_guard = false
   ```

2. Проверьте и примените изменение защиты, пока кластер работает. VM не должны удаляться или заменяться:

   ```bash
   terraform plan
   terraform apply
   ```

3. Проверьте и выполните план полного удаления:

   ```bash
   terraform plan -destroy -out=destroy.tfplan
   terraform apply destroy.tfplan
   ```

При полном удалении обычный drain workloads пропускается и разрешается выключение последнего участника etcd. Не отключайте защиту для обычного масштабирования или целевого удаления ресурсов. Передать переменную только при destroy недостаточно: сначала изменение защиты необходимо применить к state.

Убедитесь, что `terraform state list` пуст и VM кластера отсутствуют в vCenter. Перед развёртыванием нового кластера верните `cluster_destroy_guard = true`.

Если vSphere provider 2.12.0 возвращает ошибку `Powered off` при удалении VM, сохраните журналы, проверьте состояние VM и Terraform state, затем повторно проверьте план полного удаления. Не включайте VM вручную и не удаляйте записи state для обхода ошибки.

<a id="useful-commands"></a>
## Полезные команды

<a id="terraform"></a>
### Terraform

```bash
terraform fmt -check -recursive
terraform validate
terraform plan
terraform state list
```

<a id="kubernetes"></a>
### Kubernetes

```bash
kubectl get nodes -o wide
kubectl get pods -A -o wide
kubectl get events -A --sort-by=.metadata.creationTimestamp
kubectl version
```

<a id="talos-linux-and-etcd"></a>
### Talos Linux и etcd

```bash
talosctl --nodes 192.168.43.10 version
talosctl --nodes 192.168.43.10 services
talosctl --nodes 192.168.43.10 logs kubelet --tail 100
talosctl --nodes 192.168.43.10 etcd members
talosctl --nodes 192.168.43.10 etcd status
talosctl --nodes 192.168.43.10 etcd alarm list
```

Используйте доступный endpoint control-plane и при необходимости измените адреса.

<a id="important-notes"></a>
## Важные замечания

- Соблюдайте [рекомендации по безопасности модуля](../../README.ru.md#security).
- Не запускайте параллельные операции lifecycle из разных рабочих каталогов или с разных хостов.
- Изменение аппаратных ресурсов VM может потребовать перезапуска; последовательное обслуживание VM автоматически не выполняется.
- Для production используйте мониторинг, резервное копирование и проверенные процедуры восстановления.
