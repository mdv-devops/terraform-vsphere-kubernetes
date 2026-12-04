[English](README.md) | **Русский**

# Пример HA-кластера

Развёртывание и управление высокодоступным кластером Kubernetes на Talos Linux в VMware vSphere с помощью [terraform-vsphere-kubernetes](../../README.ru.md).

<a id="table-of-contents"></a>
## Содержание

- [Предварительные требования](#prerequisites)
- [Развёртывание](#deployment)
- [Доступ к кластеру](#accessing-the-cluster)
- [Группы узлов](#nodepools)
- [Сеть](#networking)
- [Дополнения Kubernetes](#kubernetes-addons)
- [Настройка жизненного цикла](#lifecycle-configuration)
- [Масштабирование кластера](#cluster-scaling)
- [Обновление Talos OS](#talos-os-upgrades)
- [Обновление Kubernetes](#kubernetes-upgrades)
- [Полное удаление кластера](#full-cluster-destruction)
- [Полезные команды](#useful-commands)
- [Важные замечания](#important-notes)

<a id="prerequisites"></a>
## Предварительные требования

См. [требования модуля](../../README.ru.md#requirements). Для необязательной проверки сертификатов kubelet дополнительно требуется OpenSSL.

<a id="deployment"></a>
## Развёртывание

Выполняйте команды из `examples/ha-cluster`.

```bash
cp terraform.tfvars.example terraform.tfvars
```

В `terraform.tfvars` настройте ресурсы vSphere, шаблон Talos, имя кластера, группы узлов, сеть, версии и дополнения. Полная конфигурация приведена в [terraform.tfvars.example](terraform.tfvars.example).

Безопасно передайте пароль vSphere:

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

Настройте `control_plane_nodepools` и `worker_nodepools` в `terraform.tfvars`. Каждая группа содержит имя, параметры CPU и Memory Hot Add и карту узлов. Для каждого узла задаются CPU, память, размер диска, статический IP, шлюз и DNS-серверы.

Имена VM формируются по шаблону `<nodepool-name>-<node-name>`, например `talos-control-plane-1` или `talos-worker-1`.

Укажите полное имя первого control-plane в `bootstrap_node_name`. Не меняйте его без необходимости после bootstrap. Для HA предпочтительны три control-plane.

<a id="networking"></a>
## Сеть

Настройте статические IP, шлюзы, DNS и NTP для своей инфраструктуры. VIP Kubernetes API (`control_plane_vip`) должен быть свободен и доступен в выбранной сети. Для доступа к Talos API используйте реальные адреса control-plane, а не Kubernetes VIP.

В качестве CNI устанавливается Flannel.

```hcl
ipv6_enabled = false
```

Этот параметр отключает IPv6 только на настроенном основном сетевом интерфейсе Talos. Loopback и внутренние интерфейсы сохраняют поддержку IPv6. Значение по умолчанию — `true`. Параметр не настраивает dual-stack Kubernetes.

<a id="kubernetes-addons"></a>
## Дополнения Kubernetes

Дополнения развёртываются через inline-манифесты Talos, сформированные из Helm-чартов, без отдельных Terraform Helm releases.

| Переменная | По умолчанию | Описание |
|---|---|---|
| `talos_ccm_enabled` | `false` | Включить одобрение serving CSR kubelet |
| `talos_ccm_helm_version` | `"0.5.8"` | Версия чарта Talos CCM |
| `talos_ccm_replicas` | `2` | Количество реплик CCM |
| `metrics_server_enabled` | `true` | Включить Metrics Server |
| `metrics_server_helm_version` | `"3.14.0"` | Версия чарта Metrics Server |
| `metrics_server_replicas` | `2` | Количество реплик Metrics Server |

Пример конфигурации:

```hcl
talos_ccm_enabled      = true
talos_ccm_helm_version = "0.5.8"
talos_ccm_replicas     = 2
metrics_server_enabled      = true
metrics_server_helm_version = "3.14.0"
metrics_server_replicas     = 2
```

<a id="talos-ccm"></a>
### Talos CCM

Talos CCM автоматически одобряет serving CSR kubelet через контроллер `node-csr-approval`. Контроллер `cloud-node` отключён. При включённом CCM сертификаты kubelet выдаются CA Kubernetes, а Metrics Server проверяет их TLS-сертификаты.

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=talos-cloud-controller-manager -o wide
kubectl get csr
kubectl -n kube-system get lease cloud-controller-manager-talos
```

Serving CSR kubelet должны получить статус `Approved,Issued`.

<a id="metrics-server"></a>
### Metrics Server

Metrics Server предоставляет метрики ресурсов для `kubectl top` и автомасштабирования по ресурсам. Без Talos CCM используется `--kubelet-insecure-tls` для совместимости с самоподписанными сертификатами kubelet.

```bash
kubectl -n kube-system get pods -l app.kubernetes.io/name=metrics-server -o wide
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
kubectl top pods -A
```

Оба дополнения используют preferred pod anti-affinity, которая не гарантирует размещение реплик на разных узлах. Отключение дополнения удаляет его inline-манифест из конфигурации; существующие ресурсы Kubernetes могут потребовать явного удаления.

<a id="kubelet-tls-verification"></a>
### Проверка TLS kubelet

При включённом CCM проверьте сертификаты относительно CA Kubernetes:

```bash
kubectl config view --raw --minify --flatten -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d > kubernetes-ca.crt
for ip in 192.168.43.{10..15}; do echo "=== $ip ==="; openssl s_client -connect "$ip:10250" -CAfile kubernetes-ca.crt -verify_ip "$ip" -verify_return_error </dev/null 2>&1 | grep -Ei 'verification|verify return code|verify error'; done
```

Замените список IP на адреса своих узлов. Ожидаемый результат — `Verify return code: 0 (ok)`. После добавления узлов проверьте их CSR, сертификаты и метрики.

<a id="lifecycle-configuration"></a>
## Настройка жизненного цикла

| Переменная | По умолчанию | Описание |
|---|---|---|
| `cluster_destroy_guard` | `true` | Защита последнего участника etcd и сохранение обычных проверок при удалении узлов |
| `node_drain_delete_emptydir_data_guard` | `true` | Защита локальных данных `emptyDir` при drain |

Оставляйте `cluster_destroy_guard = true` при обычной эксплуатации. Устанавливайте `false` только для намеренного полного удаления кластера.

Значение `node_drain_delete_emptydir_data_guard = false` разрешает drain удалять локальные данные `emptyDir`. Эти данные теряются безвозвратно. При обычном scale-in ограничения PodDisruptionBudget продолжают действовать.

Применяйте изменения защитных параметров отдельно до удаления узлов: destroy-time hooks используют конфигурацию, сохранённую в Terraform state.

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
