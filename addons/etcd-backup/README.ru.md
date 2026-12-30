[English](README.md) | **Русский**

# etcd-backup

[Модуль](../../README.ru.md) · [HA-кластер](../../examples/ha-cluster/README.ru.md)

<a id="overview"></a>
## Описание

Создаёт snapshot etcd по расписанию и загружает их во внешнее S3-совместимое хранилище (включая MinIO). Аддон по умолчанию отключён и управляется через Talos inline manifests.

CronJob `etcd-backup` работает в namespace `etcd-backup`. Init-контейнер `snapshot` использует образ `ghcr.io/siderolabs/talosctl` с настроенной версией Talos. Контейнер `upload` использует `public.ecr.aws/aws-cli/aws-cli:2.44.8`. Общий `emptyDir` хранит snapshot до загрузки; PVC не требуется.

Объекты сохраняются по пути `s3://<bucket>/<cluster_name>/etcd-YYYYMMDDTHHMMSSZ.snapshot`. Метка времени формируется в UTC при загрузке.

<a id="requirements"></a>
## Требования

См. [требования модуля](../../README.ru.md#requirements). Terraform >= 1.16.0. Дополнительные Terraform providers, Helm chart и локальный AWS CLI для работы аддона не требуются.

- Существующий S3 bucket и учётные данные доступа.
- Сетевой доступ из backup Pod к Talos API, S3 API и реестрам образов; работающий DNS и доверенные TLS-сертификаты.
- Версия Talos с поддержкой автоматических credentials Talos ServiceAccount и роли `os:etcd:backup`.

Пример S3 policy только для загрузки (замените `BUCKET` и `CLUSTER_NAME`):

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Action": ["s3:PutObject", "s3:AbortMultipartUpload"],
    "Resource": "arn:aws:s3:::BUCKET/CLUSTER_NAME/*"
  }]
}
```

Для просмотра, скачивания и восстановления используйте отдельные учётные данные. Особенности хранилища, например разрешения KMS, могут потребовать дополнительной настройки.

<a id="configuration"></a>
## Конфигурация

| Переменная | По умолчанию | Описание |
|---|---|---|
| `etcd_backup_enabled` | `false` | Включить аддон |
| `etcd_backup_schedule` | `"0 1 * * *"` | Cron-расписание UTC (ежедневно в 01:00) |
| `etcd_backup_s3_endpoint` | `null` | URL S3 API |
| `etcd_backup_s3_bucket` | `null` | Существующий bucket |
| `etcd_backup_s3_region` | `"us-east-1"` | Регион S3 |
| `etcd_backup_s3_access_key` | `null` | Access key (sensitive) |
| `etcd_backup_s3_secret_key` | `null` | Secret key (sensitive) |

Параметры корневого модуля; см. [variables.tf](../../variables.tf). Указанное расписание — значение по умолчанию аддона. Имя кластера, версию Talos и endpoint API корневой модуль передаёт автоматически.

CronJob использует `Etc/UTC`, `concurrencyPolicy: Forbid`, ограничение времени Job 600 секунд, `backoffLimit: 2` и историю из одной успешной и трёх неуспешных Job. Forbid исключает параллельные плановые Job одного CronJob, но не независимо созданные ручные Job.

<a id="installation"></a>
## Установка

В `terraform.tfvars`:

```hcl
etcd_backup_enabled     = true
etcd_backup_schedule    = "0 1 * * *"
etcd_backup_s3_endpoint = "https://s3.example.com"
etcd_backup_s3_bucket   = "etcd-backups"
etcd_backup_s3_region   = "us-east-1"
```

Безопасно передайте `TF_VAR_etcd_backup_s3_access_key` и `TF_VAR_etcd_backup_s3_secret_key` через окружение или менеджер секретов. Не переопределяйте их присваиваниями в tfvars.

```bash
terraform plan
terraform apply
```

<a id="security"></a>
## Безопасность

Namespace использует PodSecurity Restricted для enforce, audit и warn. Оба контейнера используют UID/GID 1000, `runAsNonRoot`, `fsGroup: 1000`, seccomp RuntimeDefault, read-only root filesystem, запрет privilege escalation и drop ALL capabilities. Автоматическое монтирование токена Kubernetes ServiceAccount отключено. Контейнер upload монтирует snapshot только для чтения и не получает Talos credentials.

Talos ServiceAccount запрашивает только роль `os:etcd:backup`. Доступ к Talos API настраивается корневым модулем; разрешённые роли и namespace представляют собой общие списки, а не привязку ролей к отдельным namespace. Ограничивайте доступ к этим namespace и ресурсам Talos ServiceAccount.

Учётные данные S3 сохраняются в Secret `etcd-backup-s3`, Terraform state и конфигурации Talos. Sensitive и base64 не обеспечивают шифрование. Защищайте state, планы, конфигурации, Secrets и snapshot (которые могут содержать Kubernetes Secrets). Используйте HTTPS, шифрование на стороне хранилища и соответствующие ограничения доступа.

<a id="credentials-rotation"></a>
## Ротация учётных данных

Talos автоматически выпускает и обновляет credentials в Secret `etcd-backup`. Передавать административный talosconfig в Job вручную не требуется.

Для ротации S3 передайте новые credentials в Terraform, проверьте план и примените изменения. Проверьте новый backup до отзыва старых credentials. Уже запущенные Job могут использовать старые значения; старые версии state и snapshot могут их сохранять.

<a id="high-availability"></a>
## Высокая доступность

Корневой модуль выбирает VIP control-plane при его наличии, иначе — bootstrap-узел. При работающем VIP и здоровом кворуме etcd резервное копирование может продолжаться после переключения VIP. Без VIP аддон не выбирает другой control-plane автоматически при недоступности bootstrap-узла.

<a id="backup-retention"></a>
## Хранение резервных копий

Настраивайте срок хранения через lifecycle policy S3 bucket. Ограничения истории Kubernetes Job не удаляют объекты S3. Аддон не создаёт bucket и не управляет сроком хранения, скачиванием или восстановлением. Snapshot etcd не содержит данные persistent volumes и внешних баз данных.

<a id="verification"></a>
## Проверка

```bash
kubectl get namespace etcd-backup --show-labels
kubectl -n etcd-backup get serviceaccounts.talos.dev,secrets,cronjobs
kubectl -n etcd-backup create job --from=cronjob/etcd-backup etcd-backup-test
kubectl -n etcd-backup wait --for=condition=complete job/etcd-backup-test --timeout=600s
kubectl -n etcd-backup logs job/etcd-backup-test -c snapshot
kubectl -n etcd-backup logs job/etcd-backup-test -c upload
```

Проверьте информацию о snapshot и успешную загрузку, затем наличие объекта в S3 с отдельными credentials для чтения. Для повторных тестов используйте уникальное имя Job. Плановое выполнение проверяйте командой `kubectl -n etcd-backup get cronjobs,jobs,pods`.

<a id="uninstallation"></a>
## Удаление

```hcl
etcd_backup_enabled = false
```

```bash
terraform plan
terraform apply
```

Отключение удаляет namespace аддона и его ресурсы. Ранее созданные snapshot во внешнем хранилище сохраняются. Не отключайте аддон во время активного резервного копирования.
