# Развёртывание платформы

Инструкция описывает установку, сборку, запуск, проверку и автозапуск платформы на машине разработки.
Все команды выполняются из корня репозитория.

Проверено на:
- Ubuntu 24.04.5 LTS aarch64 (виртуальная машина на Apple Silicon)
- Docker Engine 29.10.1
- Docker Compose v5.8.1
- Docker Buildx v0.39.1

## 1. Требования

- Linux x86-64 или aarch64.
- Docker Engine с плагинами `docker compose` и `docker buildx`.
- Пользователь в группе `docker`.
- Около 10 ГБ свободного места: три образа занимают около 4 ГБ, после multi-arch сборки — около 7 ГБ.
- `qemu-user-static`, если нужно запускать образы второй архитектуры.

## 2. Получение исходников

```sh
git clone https://github.com/dimasla4ee/AI-Mobile-Robot-Platform.git
cd AI-Mobile-Robot-Platform
git checkout feature/docker-platform
```

После слияния ветки в `main` переключаться не нужно.

## 3. Установка и сборка

```sh
./scripts/install.sh
```

Скрипт проверяет Docker, Compose, Buildx и QEMU, создаёт каталоги `data/` и `logs/`, валидирует конфигурацию Compose и собирает образы.

Первая сборка занимает несколько минут: скачивается родительский образ `ros:jazzy-ros-base-noble`, зафиксированный по digest.

Файлы, которые контейнеры создают в `data/` и `logs/`, принадлежат пользователю, а не root: его идентификаторы передаются в образ при сборке.

## 4. Запуск, состояние, остановка

```sh
./scripts/start.sh
./scripts/status.sh
./scripts/logs.sh --no-follow --tail 20
./scripts/restart.sh
./scripts/stop.sh
```

`status.sh` показывает контейнеры, их состояние и healthcheck, время работы, сервисы и граф ROS 2.

Ожидаемо: оба контейнера `running healthy`, узлы `/listener` и `/talker`, топик `/chatter` (издателей: 1, подписчиков: 1).

## 5. Автозапуск через systemd

```sh
sudo ./scripts/install-service.sh
systemctl status robot-platform --no-pager
sudo systemctl restart robot-platform
```

Скрипт создаёт юнит `robot-platform.service`, включает его и запускает платформу. Юнит вызывает те же `scripts/start.sh` и `scripts/stop.sh`.

Проверено: перезапуск через `systemctl restart` и запуск после перезагрузки машины.

Удаление: `sudo ./scripts/install-service.sh --uninstall`.

## 6. Мультиплатформенная сборка

```sh
./scripts/build-multiarch.sh
```

Скрипт собирает все три образа под `linux/amd64` и `linux/arm64` с тегами `1.0.0-multiarch` и в конце запускает контейнер под каждой архитектурой.

Чтобы образ второй архитектуры запустился, нужна эмуляция:

```sh
sudo apt-get install -y qemu-user-static
sudo systemctl restart systemd-binfmt
```

Без пакета `qemu-user-static` регистрация эмуляции сбрасывается после перезагрузки.

## 7. Профили оборудования

По умолчанию платформа работает без GPU и без доступа к устройствам. Профили включаются переменными окружения:

| Переменная | Файл | Что добавляет |
| --- | --- | --- |
| `GPU=1` | `docker/docker-compose.gpu.yml` | `runtime: nvidia` и переменные `NVIDIA_*` |
| `DEVICES=1` | `docker/docker-compose.devices.yml` | `/dev/ttyUSB0`, `/dev/ttyACM0`, `/dev/video0` и группы `dialout`, `video` |

```sh
GPU=1 ./scripts/start.sh
./scripts/gpu-check.sh
```

`gpu-check.sh` проверяет драйвер на хосте, наличие runtime `nvidia` в Docker и `nvidia-smi` внутри контейнера.

На машине без NVIDIA Container Toolkit профиль GPU включать нельзя: контейнеры не запустятся. Профиль устройств требует, чтобы перечисленные устройства существовали на хосте.

Проверено: рендеринг конфигурации обоих профилей и `gpu-check.sh` на машине без GPU. На реальном GPU и с реальными устройствами профили не проверялись.

## 8. Тесты

```sh
./tests/run-all.sh
```

Скрипт запускает платформу, прогоняет проверки образов, контейнеров, ROS 2 и восстановления, печатает PASS, FAIL или SKIP и записывает отчёт `docs/testing/test-report.md`.

Результат на машине разработки: 51 PASS, 0 FAIL, 1 SKIP (GPU: на машине нет NVIDIA).

Тесты перезапускают стек и занимают около двух минут. Код возврата не нулевой, если есть хотя бы один FAIL.

## 9. Состав системы

| Контейнер | Образ | Описание |
| --- | --- | --- |
| `robot-ros2` | `ai-robot/ros2:1.0.0` | Базовая ROS 2-среда, запускает `listener` |
| `robot-core` | `ai-robot/applications:1.0.0` | Прикладные узлы, запускает `talker` |

Общая конфигурация: `config/environment.env`, `config/robot.yaml`. Версии: `config/platform-versions.yaml`.

Постоянные данные: `data/`, `logs/`.

## 10. Ограничения текущей версии

- На Jetson платформа не запускалась.
- GPU на реальном оборудовании не проверялся.
- Профиль устройств с реальными портами не проверялся.
- Образ amd64 проверялся только под эмуляцией QEMU.
- В `ros2_ws` нет пакетов: работают демонстрационные узлы `talker` и `listener`.

## 11. Перенос на Jetson

Процедура не проверялась на реальном Jetson. Ожидаемый порядок:

1. Установить Ubuntu 24.04 и JetPack 7.2.1. Убедиться, что есть Docker Engine и плагины `docker compose` и `docker buildx`: `./scripts/install.sh` сообщит, если чего-то нет.
2. Клонировать репозиторий и выполнить `./scripts/install.sh` — образы соберутся под `linux/arm64` нативно.
3. Установить автозапуск с профилями: `sudo ./scripts/install-service.sh --gpu --devices`.
4. Проверить GPU: `./scripts/gpu-check.sh`.
5. Прогнать тесты: `GPU=1 ./tests/run-all.sh`.

Альтернатива без сборки на Jetson — передать готовые образы:

```sh
# на машине разработки
docker save ai-robot/base:1.0.0 ai-robot/ros2:1.0.0 ai-robot/applications:1.0.0 | gzip > robot-platform.tar.gz
scp robot-platform.tar.gz <user>@<jetson>:

# на Jetson
gunzip -c robot-platform.tar.gz | docker load
```

При передаче образов идентификаторы пользователя в них остаются от машины сборки.

Раздел будет заменён проверенной инструкцией после запуска на Jetson.