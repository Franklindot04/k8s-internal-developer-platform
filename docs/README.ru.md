# Kubernetes Internal Developer Platform

[English](https://github.com/Franklindot04/k8s-internal-developer-platform/blob/main/README.md) | [Español](README.es.md) | [Deutsch](README.de.md) | [Português](README.pt.md) | [Français](README.fr.md) | [Italiano](README.it.md) | [Русский](README.ru.md) | [Türkçe](README.tr.md) | [中文](README.zh.md)

Этот репозиторий перестраивается в портфолио-проект локальной внутренней платформы разработки (IDP) на Kubernetes с подходом local-first. Цель — продемонстрировать практическую инженерию платформ через воспроизводимые среды Kubernetes, доставку GitOps, переиспользуемый golden path с Helm, самообслуживание для разработчиков, контроль цепочки поставок ПО, применение политик, наблюдаемость, CI/CD и операционную документацию.

## Текущее состояние

Проект завершил этап доверенной публикации на Этапе 6D для репрезентативного фикстура. Этап 1 установил базовую линию восстановления и инженерии, Этап 2 добавил реальную локальную основу кластера на Kind, Этап 3 добавил bootstrap Argo CD и доказательство реконсиляции, Этап 4 добавил переиспользуемый контракт workload с Helm и валидацию runtime через GitOps, Этап 5 добавил основу самообслуживания для разработчиков, а Этап 6 теперь имеет проверенную в продакшене доверенную публикацию в защищённой ветке `main` с авторитетной передачей digest.

Локальная основа Kubernetes реализована с помощью Kind. Argo CD устанавливается из зафиксированного и проверенного по checksum манифеста upstream, затем используется для реконсиляции минимального состояния bootstrap платформы и демонстрационного workload golden path. Этап 5 может валидировать, планировать, генерировать и проверять артефакты репозитория `PlatformService`. Этап 6 определил архитектуру цепочки поставок, репрезентативный фикстур сборки, путь доказательств для недоверенных PR и путь доверенной публикации OCI через публичный авторитетный digest. Подпись, криптографическая provenance или аттестация, аттестации, прикреплённые к registry, политики Kyverno, наблюдаемость, промоушен между окружениями и будущие workflows доставки приложений остаются целевыми возможностями для последующих этапов.

## Целевые возможности

- Воспроизводимая локальная платформа Kubernetes на основе Kind
- Реконсиляция GitOps с Argo CD
- Переиспользуемая упаковка приложений производственного качества с Helm
- Генерация сервисов через самообслуживание для разработчиков
- Workflows валидации и CI/цепочки поставок с GitHub Actions
- Доверенная публикация OCI, неизменяемые digest образов, SBOM, доказательства уязвимостей и будущая provenance
- Применение нативных политик Kubernetes с Kyverno
- Метрики, логи, трассировка, алерты и операционные рекомендации SRE
- Чёткая архитектура, ADR, записи восстановления и документация roadmap

## Краткое описание архитектуры

Запланированная платформа разделяет bootstrap инфраструктуры, возможности платформы, референсные workload, инструменты для разработчиков и документацию. Локальный демонстрационный путь сможет выполняться без обязательных расходов на облако, при этом архитектура оставляет место для будущего опционального облачного референсного развёртывания.

См. [docs/architecture/platform-overview.md](architecture/platform-overview.md) для целевой архитектуры и текущего состояния репозитория. См. [docs/supply-chain-architecture.md](supply-chain-architecture.md) для контрактов доверия, артефактов, доказательств, публикации и передачи цепочки поставок Этапа 6.

Для краткого пути ревьюзера через реализованное ядро платформы см. [docs/runbooks/platform-walkthrough.md](runbooks/platform-walkthrough.md).

## Структура репозитория

- `infra/` — bootstrap кластера, конфигурация bootstrap control-plane Argo CD, будущая инфраструктура окружений и bootstrap политик платформы.
- `platform/` — управляемое через GitOps состояние bootstrap платформы, переиспользуемый Helm chart golden path и будущие дополнения и общие контракты платформы.
- `services/` — источники намерений сервисов, генерируемые и управляемые платформой артефакты сервисов и будущие референсные workload.
- `tools/` — инструменты для разработчиков, генерация сервисов и вспомогательные инструменты репозитория.
- `docs/` — архитектура, ADR, решения по восстановлению, roadmap и будущая документация для разработчиков и операторов.
- `.github/` — workflows валидации репозитория и доказательства локальной платформы.
- `scripts/` — валидация репозитория, локальный Kubernetes, GitOps, Helm chart и скрипты жизненного цикла golden path.

Детальный контракт директорий задокументирован в [docs/repository/structure-contract.md](repository/structure-contract.md).

## Roadmap

Roadmap реализации фиксирует завершённое ядро референсной платформы local-first и опциональные области будущего расширения. Последующие работы по политикам, наблюдаемости, промоушену, provenance и порталу относятся к будущему объёму и не являются блокирующими для проверки текущего ядра.

См. [docs/roadmap/implementation-roadmap.md](roadmap/implementation-roadmap.md).

## Валидация

Репозиторий включает небольшую базовую линию статической валидации:

```bash
make help
make verify-tools
make validate
```

Валидация проверяет структуру репозитория, гигиену Markdown и внутренние ссылки, синтаксис YAML для существующих файлов, синтаксис shell и YAML workflows GitHub Actions. Она не создаёт кластер Kubernetes, не устанавливает Argo CD, не разворачивает workload, не публикует артефакты и не требует облачных учётных данных.

## Локальный Kubernetes

Этап 2 предоставляет воспроизводимую локальную основу Kubernetes с использованием именного кластера Kind:

```bash
make verify-cluster-tools
make cluster-create
make cluster-status
make cluster-validate
make cluster-delete
```

Локальная платформа использует имя кластера `idp-local` и контекст kubeconfig `kind-idp-local`. См. [docs/local-kubernetes.md](local-kubernetes.md) для поддерживаемых версий, поведения жизненного цикла, валидации и устранения неполадок.

## Control Plane GitOps

Этап 3 предоставляет воспроизводимый локальный control plane Argo CD и минимальный управляемый через Git ресурс bootstrap:

```bash
make gitops-install
make gitops-bootstrap
make gitops-status
make gitops-validate
make gitops-test-reconciliation
make gitops-delete
```

GitOps bootstrap использует namespace `argocd`, по умолчанию реконсиляет Application `platform-bootstrap` из `main` и демонстрирует исправление дрейфа и пересоздание управляемых ресурсов. См. [docs/gitops.md](gitops.md).

## Helm Chart Golden Path

Этап 4 предоставляет переиспользуемый Helm chart для обычных HTTP-сервисов:

```bash
make verify-helm-tools
make helm-validate
make golden-path-bootstrap
make golden-path-status
make golden-path-validate
make golden-path-delete
```

Chart разворачивается через Argo CD, использует выделенные AppProject `golden-path` и Application `golden-path-demo` и проверяет безопасные значения по умолчанию, включая зафиксированные через digest образы, probes, ресурсы, security contexts, маршрутизацию Service, данные ConfigMap и обработку сбоев. См. [docs/golden-path.md](golden-path.md).

## Вклад

Вклад использует короткоживущие ветки и pull request в `main`. Исторические ветки сохраняются для атрибуции и доказательств восстановления; их не следует использовать напрямую как основу для новой реализации.

См. [CONTRIBUTING.md](https://github.com/Franklindot04/k8s-internal-developer-platform/blob/main/CONTRIBUTING.md).

## Историческое восстановление

Форензивный аудит заключил, что исторические ветки содержат полезные концепции дизайна, но не должны сливаться целиком. Будущая работа намеренно восстановит или пере реализует одобренные концепции, сохранив при этом атрибуцию контрибьюторов.

См. [docs/recovery/historical-recovery.md](recovery/historical-recovery.md).
