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
- Опциональное распределение узлов по ESXi-хостам через Node Anti-Affinity в vSphere DRS.
- Flannel или Cilium CNI с защитой от смены после развёртывания.
- Gateway API CRD, интегрированные дополнения и начальное перераспределение Deployment.
- Плановое резервное копирование etcd в S3-совместимое хранилище.
- Вывод сгенерированных kubeconfig и talosconfig.

<a id="requirements"></a>
## Требования

- Terraform >= 1.16.0.
- VMware vSphere с существующим шаблоном Talos VM, datacenter, datastore, сетью, resource pool и папкой VM.
- Сетевой доступ к vCenter, узлам Talos, Kubernetes API и необходимым репозиториям провайдеров и дополнений.

Для Node Anti-Affinity дополнительно необходим compute cluster vSphere с включённым DRS и права на управление его правилами VM Anti-Affinity.

### Локальные утилиты

| Утилита | Требование |
|---|---|
| Bash | Доступен в PATH (или задан через `bash_interpreter`) |
| `talosctl` | Совместим с целевой версией Talos |
| `kubectl` | Отличается от версии Kubernetes API server не более чем на одну минорную версию |
| `jq` | Доступен в PATH |
| `timeout` | Поддерживает аргументы длительности, например `5s` |
| `base64` | Поддерживает `-d` |
| `sort` | Поддерживает `-V` |

Также предполагается наличие стандартных консольных утилит (включая `awk`, `sed`, `grep`, `tee`, `paste` и `mktemp`). Helm CLI не требуется: модуль использует Terraform Helm provider.

При обычном планировании Terraform модуль автоматически проверяет семь перечисленных выше зависимостей с помощью [preflight.sh](scripts/preflight.sh). При отсутствии зависимостей или неподдерживаемых параметрах команд планирование завершается с сообщением об ошибке.

### Подготовка окружения

- **Linux:** установите Bash, GNU Coreutils, jq, Terraform, talosctl и kubectl из репозиториев дистрибутива или официальных бинарных файлов.
- **Windows:** запускайте Terraform из Git Bash, обеспечив доступность необходимых CLI-утилит в PATH. Git Bash должен выбираться раньше других реализаций Bash.
- **macOS:** установите необходимые утилиты и GNU Coreutils через Homebrew. Системного Bash достаточно для протестированных сценариев.

Для macOS:

```bash
brew install coreutils jq
export PATH="$(brew --prefix coreutils)/libexec/gnubin:$PATH"
```

Для постоянного применения добавьте настройку PATH в файл инициализации оболочки. Terraform, talosctl и kubectl установите отдельно, если они ещё не установлены.

### Протестированные окружения

Следующие версии использовались при кроссплатформенном тестировании жизненного цикла кластера. Они не являются дополнительными минимальными требованиями.

| Компонент | Linux | Windows (Git Bash) | macOS |
|---|---|---|---|
| ОС / архитектура | Ubuntu 24.04.4 / amd64 | Windows / amd64 | macOS 26.6.2 / arm64 |
| Bash | 5.2.21 | 5.2.37 | 3.2.57 |
| Terraform | 1.17.3 | 1.17.2 | 1.16.6 |
| talosctl | 1.14.8 | 1.14.6 | 1.14.4 |
| kubectl | 1.37.4 | Не зафиксирована | 1.22.0* |
| Helm CLI (необязательный) | 4.3.3 | Не зафиксирована | 3.17.0 |
| Git | 2.43.0 | Не зафиксирована | 2.50.1 |

\* Тестирование жизненного цикла на macOS прошло успешно с kubectl 1.22.0, однако эта версия выходит за пределы поддерживаемой разницы версий Kubernetes. Используйте совместимую версию kubectl.

Требования к провайдерам указаны в [versions.tf](versions.tf), а выбранные версии — в [lock-файле HA-примера](examples/ha-cluster/.terraform.lock.hcl).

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
| [etcd-backup](addons/etcd-backup/README.ru.md) | `false` |

Большинство дополнений управляется через манифесты Talos. Prometheus устанавливается отдельным Terraform Helm release после синхронизации необходимых ресурсов. CRD Prometheus Operator управляются отдельно и по умолчанию включены.

При выборе Cilium модуль может автоматически создать Gateway с выделенным VIP через LB IPAM и L2 Announcements. MetalLB может одновременно обслуживать обычные LoadBalancer Services без класса. Опциональные [JSON Access Logs](addons/cilium/README.ru.md#gateway-access-logs) включаются через `cilium_gateway_access_logs_enabled` (по умолчанию `false`). Подробнее: [Cilium Gateway API](addons/cilium/README.ru.md#gateway-api).

<a id="configuration"></a>
## Конфигурация

- [Группы узлов](examples/ha-cluster/README.ru.md#nodepools)
- [Сеть](examples/ha-cluster/README.ru.md#networking)
- [Node Anti-Affinity](#node-anti-affinity)
- [Дополнения Kubernetes](examples/ha-cluster/README.ru.md#kubernetes-addons)
- [Настройка жизненного цикла](examples/ha-cluster/README.ru.md#lifecycle-configuration)

Все входные параметры модуля описаны в [variables.tf](variables.tf), выходные — в [outputs.tf](outputs.tf).

<a id="node-anti-affinity"></a>
### Node Anti-Affinity

Модуль может создавать штатные правила VM Anti-Affinity в vSphere DRS для распределения узлов Kubernetes по ESXi-хостам. Правила для control-plane и worker управляются независимо: по одному правилу на каждый тип узлов, объединяющему все соответствующие nodepool.

| Переменная | По умолчанию | Описание |
|---|---|---|
| `vsphere_compute_cluster` | `null` | Имя или путь в инвентаре compute cluster; обязателен при создании хотя бы одного правила Anti-Affinity. |
| `control_plane_anti_affinity` | `"disabled"` | Политика Anti-Affinity для control-plane. |
| `worker_anti_affinity` | `"disabled"` | Политика Anti-Affinity для worker. |

| Политика | Поведение |
|---|---|
| `disabled` | Правило для данного типа узлов не создаётся. |
| `preferred` | DRS по возможности размещает VM на разных хостах; при необходимости допускается нарушение правила. |
| `required` | Обязательное разделение VM; недостаток подходящих хостов может препятствовать размещению, миграции или восстановлению VM. |

Пример конфигурации:

```hcl
vsphere_compute_cluster     = "compute-cluster"
control_plane_anti_affinity = "preferred"
worker_anti_affinity        = "preferred"
```

Правило создаётся только при наличии не менее двух VM соответствующего типа и политике, отличной от `disabled`. Terraform формирует состав правил на основе ID управляемых VM. При уменьшении количества узлов до одного соответствующее правило удаляется, а при обратном масштабировании создаётся заново. Сторонние правила DRS не управляются модулем.

Модуль не включает DRS и не привязывает VM к конкретным хостам. Фактическое размещение и автоматическая миграция зависят от настроек DRS, доступных ресурсов и других ограничений размещения. Независимые правила не запрещают размещение control-plane и worker на одном хосте.

Для обратной совместимости в модуле по умолчанию используется `disabled`. В HA-примере используется `preferred`; если DRS недоступен, установите обе политики в `disabled`. Перед использованием `required` убедитесь в наличии достаточного количества подходящих хостов для каждого типа узлов, в том числе при обслуживании и отказах хостов. Режим `preferred` проверен на существующем кластере, включая уменьшение и обратное увеличение количества узлов; режим `required` и обновление состава существующего правила in-place отдельно не тестировались.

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
- Защищайте S3 credentials и snapshot etcd: они могут содержать конфиденциальные данные. Учётные данные S3 сохраняются в Terraform state и конфигурации Talos.

Пометка значений Terraform как sensitive сама по себе не шифрует их.
