# Отчёт о разработке контейнеризированной программной инфраструктуры робота

Роль: студент №2 — Embedded Linux / DevOps Developer.
Ветка: `feature/docker-platform`, состояние на коммит `040aaaf` от 2026-12-10.
Машина разработки: Ubuntu 24.04.5 LTS aarch64 (виртуальная машина на Apple Silicon), ядро 6.8.0-151-generic, Docker Engine 29.10.1, Docker Compose 5.8.1, Docker Buildx v0.39.1.

## 1. Цель и задачи работы

Цель: создать воспроизводимую среду развёртывания, сборки, запуска и обслуживания программного обеспечения робота на NVIDIA Jetson Orin NX 16GB (техническое задание №2 из `README.md`).

| № | Задача | Результат | Где |
| --- | --- | --- | --- |
| 1 | Изучить архитектуру Jetson и JetPack | Технический обзор | `docs/architecture/overview.md`, разделы 2 и 6 |
| 2 | Изучить Ubuntu для ARM64 | Технический обзор | `docs/architecture/overview.md`, разделы 2 и 5 |
| 3 | Изучить Docker Engine и Compose | Обзор и рабочая конфигурация | `docs/architecture/overview.md`, раздел 4; `docker/docker-compose.yml` |
| 4 | Изучить ARM64-контейнеризацию | Сборка под две архитектуры | `docs/architecture/overview.md`, раздел 5; `scripts/build-multiarch.sh` |
| 5 | Подготовить базовый Dockerfile | Базовый образ | `docker/base/Dockerfile` |
| 6 | Создать ROS 2 Docker-образ | Рабочий контейнер | `docker/ros2/Dockerfile`, `docker/ros2/entrypoint.sh` |
| 7 | Подготовить Docker Compose | Запуск двух сервисов одной командой | `docker/docker-compose.yml` |
| 8 | Настроить контейнерную сеть | Обмен сообщениями между контейнерами | `network_mode: host`, `ipc: host` |
| 9 | Настроить постоянное хранение данных | Каталоги `data/` и `logs/` на хосте | `docker/docker-compose.yml`, `scripts/backup.sh` |
| 10 | Настроить переменные окружения | Общая конфигурация сервисов | `config/environment.env` |
| 11 | Реализовать скрипты управления | Сборка, запуск, остановка, статус, журналы | `scripts/` |
| 12 | Настроить мониторинг контейнеров | Healthcheck и статус ROS 2 | `docker/docker-compose.yml`, `scripts/status.sh` |
| 13 | Подготовить механизм автоматического перезапуска | Restart policy и автозапуск | `docker/docker-compose.yml`, `deploy/systemd/robot-platform.service.in` |
| 14 | Изучить NVIDIA Container Runtime | Профиль GPU | `docs/architecture/overview.md`, раздел 6; `docker/docker-compose.gpu.yml`; `scripts/gpu-check.sh` |
| 15 | Подготовить документацию развёртывания | Руководство и диагностика | `docs/installation/` |

## 2. Анализ существующих решений

| Задача | Альтернативы | Выбор | Почему |
| --- | --- | --- | --- |
| Дистрибутив ROS 2 | Humble (LTS до 31.05.2027, Ubuntu 22.04); Jazzy (LTS до 31.05.2029, Ubuntu 24.04) | Jazzy | JetPack 7.2.1 поставляется с Ubuntu 24.04; Jazzy поддерживает arm64 и amd64 на этой версии Ubuntu, поэтому среда одинакова на машине разработки и на Jetson |
| Базовый образ | официальный `ros:jazzy-ros-base-noble`; свой образ на `ubuntu:24.04` с репозиторием ROS | официальный образ по digest | установка ROS уже сделана и проверена; digest фиксирует точный набор слоёв |
| Сеть контейнеров | bridge с пробросом портов; `network_mode: host` | `host` | DDS Discovery использует multicast и динамические порты; в bridge их пришлось бы пробрасывать и настраивать вручную |
| Разделяемая память | свой `/dev/shm` у каждого контейнера; `ipc: host`; только UDP | `ipc: host` | без общего `/dev/shm` сообщения между контейнерами не доставлялись; переход только на UDP не помог |
| Хранение данных | именованные тома Docker; bind mounts | bind mounts | данные и журналы доступны на хосте без `docker cp`, резервная копия делается обычным `tar` |
| Доступ к GPU | флаг `--gpus`; явный `runtime: nvidia` | `runtime: nvidia` | `--gpus` совместим только с режимом `legacy`; явный runtime работает во всех режимах |
| Сборка под две архитектуры | нативная сборка на каждой архитектуре; buildx с QEMU; кросс-компиляция | buildx с QEMU | одна команда без изменений Dockerfile; QEMU подтверждает только архитектуру образа |
| Автозапуск | только restart policy; systemd-юнит | systemd-юнит и restart policy | systemd поднимает платформу после загрузки, restart policy перезапускает контейнер при падении процесса |
| Оркестрация | Docker Compose; Kubernetes | Docker Compose | один робот и два обязательных контейнера; Kubernetes потребовал бы отдельной инфраструктуры |

## 3. Обоснование выбора технологий и версий

| Компонент | Версия | Статус |
| --- | --- | --- |
| Аппаратная платформа | NVIDIA Jetson Orin NX 16GB, aarch64 | целевая, не проверялась |
| ОС и JetPack | Ubuntu 24.04 LTS, JetPack 7.2.1, Jetson Linux 39.2.1 | целевая, не проверялась |
| ROS 2 | Jazzy Jalisco, `rmw_fastrtps_cpp` | проверено в контейнерах |
| Базовый образ | `ros:jazzy-ros-base-noble` по digest `sha256:c7f97b40…f75c` | проверено |
| Docker Engine | 29.10.1 | проверено на машине разработки |
| Docker Compose | 5.8.1 (плагин `docker compose`) | проверено |
| Docker Buildx | v0.39.1 | проверено |
| Python | 3.12 | системная версия Ubuntu 24.04 |
| C++ | C++17 | целевая версия |
| CUDA, TensorRT | 13.2.2, 10.16.2 | целевые версии из README, не проверялись |
| NVIDIA Container Toolkit | не установлен | не проверялся |

- Все версии собраны в `config/platform-versions.yaml`.
- README рекомендует вести разработку на amd64. Фактически разработка велась на arm64, поэтому целевая архитектура проверялась нативно, а amd64 — через эмуляцию QEMU.
- В образы не устанавливаются CUDA и драйверы: они остаются на хосте, как рекомендует README.

## 4. Архитектура разработанного решения

Платформа состоит из трёх образов и двух контейнеров. Подробное описание — в `docs/architecture/architecture.md`.

- `robot-ros2` (образ `ai-robot/ros2:1.0.0`) — базовая ROS 2-среда, запускается первой.
- `robot-core` (образ `ai-robot/applications:1.0.0`) — прикладные узлы, запускается после перехода `robot-ros2` в `healthy`.
- Оба контейнера работают в сети хоста и используют общий `/dev/shm`, поэтому узлы обмениваются сообщениями через Fast DDS без настройки адресов.
- Данные, журналы и конфигурация лежат на хосте и сохраняются при пересоздании контейнеров.
- Healthcheck проверяет узел своего сервиса, restart policy перезапускает контейнер при падении процесса, systemd поднимает платформу после загрузки.
- Профили GPU и устройств включаются переменными `GPU=1` и `DEVICES=1`; по умолчанию платформа работает без них.

## 5. Структура программного проекта

    AI-Mobile-Robot-Platform/
    ├── docker/
    │   ├── base/Dockerfile
    │   ├── ros2/{Dockerfile,entrypoint.sh}
    │   ├── applications/{Dockerfile,requirements.txt}
    │   └── docker-compose{,.gpu,.devices}.yml
    ├── config/{environment.env,robot.yaml,platform-versions.yaml}
    ├── scripts/          # install, build, build-multiarch, start, stop, restart,
    │                     # status, logs, backup, gpu-check, install-service, lib
    ├── deploy/systemd/robot-platform.service.in
    ├── tests/{run-all.sh,lib.sh,docker/,ros2/,integration/}
    ├── docs/{architecture,installation,testing,reports}/
    ├── data/             # данные робота, не в Git
    ├── logs/             # журналы, не в Git
    └── ros2_ws/          # пакеты ROS 2 — зона студента №1

## 6. Описание реализованных модулей

| Модуль | Файлы | Назначение |
| --- | --- | --- |
| Базовый образ | `docker/base/Dockerfile` | инструменты сборки и пользователь `robot` с UID и GID машины сборки |
| Образ ROS 2 | `docker/ros2/Dockerfile`, `docker/ros2/entrypoint.sh` | сборка `ros2_ws`, точка входа с подключением окружения ROS 2 |
| Образ приложений | `docker/applications/Dockerfile`, `docker/applications/requirements.txt` | виртуальное окружение Python с зависимостями |
| Compose и профили | `docker/docker-compose.yml`, `docker/docker-compose.gpu.yml`, `docker/docker-compose.devices.yml` | запуск сервисов, healthcheck, restart policy, тома, профили оборудования |
| Конфигурация | `config/environment.env`, `config/robot.yaml`, `config/platform-versions.yaml` | переменные окружения, параметры робота, версии стека |
| Скрипты управления | `scripts/*.sh` | установка, сборка, запуск, остановка, статус, журналы, резервная копия, проверка GPU |
| Автозапуск | `deploy/systemd/robot-platform.service.in`, `scripts/install-service.sh` | юнит systemd и его установка |
| Тесты | `tests/run-all.sh`, `tests/lib.sh`, `tests/docker/`, `tests/ros2/`, `tests/integration/` | приёмочный прогон и отчёт |
| Документация | `docs/architecture/`, `docs/installation/`, `docs/testing/`, `docs/reports/` | обзор, архитектура, развёртывание, диагностика, испытания, этот отчёт |

## 7. Инструкция по установке и настройке

    ./scripts/install.sh              # проверка окружения и сборка образов
    sudo ./scripts/install-service.sh # автозапуск через systemd

Требования, профили оборудования и перенос на Jetson описаны в `docs/installation/deployment.md`.

## 8. Инструкция по запуску и демонстрации

    ./scripts/start.sh                      # 1. запуск одной командой
    ./scripts/status.sh                     # 2. состояние контейнеров и ROS 2
    ./scripts/logs.sh --no-follow --tail 5  # 3. обмен сообщениями в журналах
    docker stop robot-core                  # 4. остановка одного контейнера
    ./scripts/start.sh                      # 5. восстановление
    ./scripts/stop.sh                       # 6. остановка платформы

    ./tests/run-all.sh                      # весь сценарий автоматически

Сценарий повторяет приёмочный из README: сборка образов, запуск одной командой, публикация и приём сообщений, проверка состояния ROS 2 и Docker, остановка и восстановление контейнера, проверка сохранности данных и конфигурации.

## 9. Результаты испытаний

Приёмочный прогон `./tests/run-all.sh` 2026-12-09 22:19 UTC, коммит `6927ae1`: 51 PASS, 0 FAIL, 1 SKIP. Полный отчёт — `docs/testing/test-report.md`.

| Группа | PASS | FAIL | SKIP |
| --- | --- | --- | --- |
| Запуск платформы | 1 | 0 | 0 |
| Образы | 11 | 0 | 0 |
| Compose и контейнеры | 23 | 0 | 1 |
| ROS 2 | 6 | 0 | 0 |
| Восстановление и сохранность | 10 | 0 | 0 |
| Итого | 51 | 0 | 1 |

- Проверено: три образа собираются и запускаются; внутри Ubuntu 24.04, ROS 2 Jazzy и непривилегированный пользователь; обе архитектуры запускаются (amd64 через QEMU); оба контейнера `healthy`; в топике `/chatter` один издатель и один подписчик, сообщения доходят.
- Проверено: падение процесса внутри контейнера перезапускается restart policy (`RestartCount` 0 → 1); после ручной остановки контейнер не поднимается; `scripts/start.sh` восстанавливает его; данные и конфигурация сохраняются.
- Проверено отдельно: `systemctl restart robot-platform` и перезагрузка машины поднимают платформу, оба контейнера `healthy`.
- SKIP: GPU — на машине разработки нет NVIDIA Container Toolkit.

## 10. Выявленные ограничения и проблемы

Ограничения:

- Платформа не запускалась на Jetson; профили GPU и устройств на реальном оборудовании не проверялись.
- Образ amd64 проверялся только под эмуляцией QEMU.
- В `ros2_ws` нет рабочих узлов: работают демонстрационные `talker` и `listener`.
- Обмен с другими машинами по сети не проверялся.
- Идентификаторы пользователя в образах соответствуют машине сборки: при переносе готовых образов на другую машину файлы в `data/` могут принадлежать другому пользователю.
- Тесты рассчитаны на один хост с уже собранными образами.

Проблемы, решённые в ходе работы:

| Симптом | Причина | Решение |
| --- | --- | --- |
| `exec format error` при запуске точки входа | файл не распознавался как скрипт | файл пересоздан, образ пересобран |
| `listener` не получает сообщения | у каждого контейнера свой `/dev/shm` | `ipc: host` |
| `docker compose down` выполняется около 10 секунд | PID 1 не обрабатывает сигнал | `init: true` |
| `ModuleNotFoundError: rclpy` в `docker exec` | окружение ROS 2 не загружено | вызов команд через `/entrypoint.sh` |
| `robot-core` всегда `unhealthy` | healthcheck искал узел чужого сервиса | проверка узла `talker` |
| Контейнер не перезапускается после `docker kill` | причина не установлена | перезапуск проверяется падением процесса внутри контейнера |
| Тест multi-arch помечался SKIP после перезагрузки | регистрация эмуляции сбрасывалась | постоянная установка `qemu-user-static` |

Подробно симптомы и диагностика описаны в `docs/installation/troubleshooting.md`.

## 11. Рекомендации по дальнейшему развитию

1. Интегрировать `ros2_ws` студента №1: заменить демонстрационные узлы на launch-файлы `robot_bringup`, а healthcheck — на имя рабочего узла. Состав контейнеров, сеть и тома не меняются.
2. Провести аппаратную приёмку на Jetson: `./scripts/install.sh`, `sudo ./scripts/install-service.sh --gpu --devices`, `./scripts/gpu-check.sh`, `GPU=1 ./tests/run-all.sh`. После этого уточнить версии в `config/platform-versions.yaml`.
3. Настроить CI на GitHub Actions: сборку multi-arch и прогон тестов при каждом push, публикацию образов в реестр. Тогда на Jetson не придётся собирать образы.
4. Добавить дополнительные контейнеры из README: `robot-api`, `robot-dashboard`, `robot-monitoring`.
5. Автоматизировать резервное копирование: таймер systemd для `scripts/backup.sh`.
6. Проверить обмен с внешними машинами (например, с компьютером оператора) и при необходимости настроить Fast DDS.
7. Зафиксировать версии системных пакетов в образах для полной воспроизводимости.

## Приложения

А. Схема архитектуры — `docs/architecture/architecture.md`, раздел 1.

Б. Листинги основных конфигураций: `docker/docker-compose.yml`, `docker/base/Dockerfile`, `docker/ros2/Dockerfile`, `docker/ros2/entrypoint.sh`, `docker/applications/Dockerfile`, `config/environment.env`, `config/robot.yaml`, `config/platform-versions.yaml`, `deploy/systemd/robot-platform.service.in`.

В. Результаты тестирования — `docs/testing/test-report.md`.

Г. Выводы успешных запусков и скриншоты — `docs/reports/evidence/`.

Д. Основные коммиты ветки:

| Коммит | Что сделано |
| --- | --- |
| `98ee691` | зафиксированы версии стека |
| `cea6689` | начат технический обзор |
| `37acffe`, `a177705`, `907a353` | созданы образы base, ros2, applications |
| `ba0c4f8` | создана конфигурация Compose |
| `49461ec`, `6340864`, `f10a93e` | скрипты управления и резервного копирования |
| `f1e368b` | возвращён `ipc: host`, исправлена проба ROS 2 |
| `c3cb64a`, `dc8ff3c` | healthcheck и restart policy |
| `5716e00` | базовый образ зафиксирован по digest |
| `4e87cad` | мультиплатформенная сборка |
| `e8b0586` | автозапуск через systemd |
| `8eceef8` | профили GPU и устройств |
| `6927ae1` | приёмочные тесты |
| `b7375d6` | отчёт об испытаниях |
| `be3326b` | руководство по развёртыванию и диагностика |
| `040aaaf` | описание архитектуры |

Источники:

- ROS 2 release schedule — endoflife.date URL: https://endoflife.date/ros-2 (дата обращения: 2026-12-10)
- ROS 2 Jazzy Jalisco Released — Open Robotics URL: https://www.openrobotics.org/blog/2024/5/ros-jazzy-jalisco-released (дата обращения: 2026-12-10)
- Multi-platform builds | Docker Docs URL: https://docs.docker.com/build/building/multi-platform/ (дата обращения: 2026-12-10)
- Overview — NVIDIA Container Toolkit URL: https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/index.html (дата обращения: 2026-12-10)
