# Архитектура платформы

Документ описывает, из чего состоит платформа и как её части связаны: образы, контейнеры, сеть, хранение данных, отказоустойчивость и профили оборудования. Команды установки и запуска приведены в `docs/installation/deployment.md`.

## 1. Схема

    Хост (Ubuntu 24.04)
    │
    ├─ systemd: robot-platform.service
    │    └─ scripts/start.sh -> docker compose up -d
    │
    ├─ Docker Engine
    │    ├─ robot-ros2 (ai-robot/ros2:1.0.0)
    │    │    └─ узел /listener
    │    ├─ robot-core (ai-robot/applications:1.0.0)
    │    │    └─ узел /talker
    │    ├─ обмен: топик /chatter, Fast DDS
    │    └─ общее: сеть хоста, /dev/shm хоста, init-процесс
    │
    └─ Файлы
         ├─ data/             -> /data                  (чтение и запись)
         ├─ logs/             -> /logs                  (чтение и запись)
         └─ config/robot.yaml -> /etc/robot/robot.yaml  (только чтение)

## 2. Образы

| Образ | Родитель | Что добавляет | Команда по умолчанию |
| --- | --- | --- | --- |
| `ai-robot/base:1.0.0` | `ros:jazzy-ros-base-noble` по digest | инструменты сборки (build-essential, cmake, colcon, rosdep), сетевые утилиты, пользователь `robot`, каталог `/ros2_ws` | нет |
| `ai-robot/ros2:1.0.0` | `ai-robot/base:1.0.0` | собранный `ros2_ws` в `/ros2_ws/install`, демонстрационные узлы `demo_nodes_cpp`, `/entrypoint.sh` | `ros2 run demo_nodes_cpp listener` |
| `ai-robot/applications:1.0.0` | `ai-robot/ros2:1.0.0` | виртуальное окружение `/opt/venv` с зависимостями из `requirements.txt` | `ros2 run demo_nodes_cpp talker` |

- Родительский образ зафиксирован по digest, поэтому сборка воспроизводима на любой машине. Digest указан в `docker/base/Dockerfile` и `config/platform-versions.yaml`.
- Пользователь `robot` создаётся с UID и GID того, кто собирает образ (`HOST_UID`, `HOST_GID` в `scripts/build.sh`). Благодаря этому файлы в `data/` и `logs/` принадлежат пользователю, а не root.
- `/entrypoint.sh` подключает `/opt/ros/$ROS_DISTRO/setup.bash` и `/ros2_ws/install/setup.bash`, после чего выполняет переданную команду. Поэтому `docker exec` и healthcheck вызывают команды через `/entrypoint.sh`.
- Теги: `1.0.0` — рабочие образы, `dev` — те же образы для разработки, `1.0.0-multiarch` — сборка под две архитектуры.

## 3. Контейнеры

| Контейнер | Образ | Узел | Роль |
| --- | --- | --- | --- |
| `robot-ros2` | `ai-robot/ros2:1.0.0` | `/listener` | базовая ROS 2-среда, запускается первой |
| `robot-core` | `ai-robot/applications:1.0.0` | `/talker` | прикладные узлы, запускается после перехода `robot-ros2` в `healthy` |

- Оба контейнера запускаются с `init: true`: PID 1 занимает init-процесс, который обрабатывает сигналы, поэтому остановка не ждёт таймаут.
- `talker` и `listener` — временные демонстрационные узлы ROS 2, пока в `ros2_ws` нет рабочих узлов. После интеграции `ros2_ws` команды запуска заменяются launch-файлами `robot_bringup`, а healthcheck — именем узла студента №1. Состав контейнеров, сеть и тома при этом не меняются.

## 4. Сеть и обмен данными

| Настройка | Значение | Зачем |
| --- | --- | --- |
| `network_mode` | `host` | контейнеры работают в сети хоста: без NAT и проброса портов |
| `ipc` | `host` | общий `/dev/shm`: Fast DDS передаёт сообщения между узлами одного хоста через разделяемую память |
| `RMW_IMPLEMENTATION` | `rmw_fastrtps_cpp` | реализация DDS, которую использует ROS 2 |
| `ROS_DOMAIN_ID` | `42` | изоляция от других ROS 2-систем в той же сети |

- Узлы находят друг друга через DDS Discovery автоматически, адреса не прописываются.
- Без `ipc: host` контейнеры не видели сообщения друг друга: у каждого контейнера свой `/dev/shm`. Переход только на UDP (`FASTRTPS_BUILTIN_TRANSPORTS=UDPv4`) на машине разработки не помог.
- Внутри контейнеров нет отдельной сети, поэтому `ports:` и `extra_hosts` не нужны.
- Проверено: обмен между двумя контейнерами на одном хосте. Обмен с другими машинами по сети не проверялся.

## 5. Хранение данных и конфигурация

| На хосте | В контейнере | Режим | Что хранится |
| --- | --- | --- | --- |
| `data/` | `/data` | чтение и запись | данные робота |
| `logs/` | `/logs` | чтение и запись | журналы узлов |
| `config/robot.yaml` | `/etc/robot/robot.yaml` | только чтение | параметры робота |
| `config/environment.env` | переменные окружения | только чтение | `ROS_DOMAIN_ID`, `RMW_IMPLEMENTATION`, `ROBOT_CONFIG` |

- Данные и журналы лежат на хосте и сохраняются при пересоздании контейнеров (проверено тестом).
- Путь к конфигурации внутри контейнера берётся из переменной `ROBOT_CONFIG`.
- Резервная копия: `scripts/backup.sh` упаковывает `config/` и `data/` в `backups/robot-platform-<дата>.tar.gz` и проверяет архив.

## 6. Отказоустойчивость и автозапуск

- Healthcheck: проба на `rclpy` через `/entrypoint.sh` ищет узел своего сервиса — `listener` в `robot-ros2`, `talker` в `robot-core`. Интервал 15 с, таймаут 10 с, 3 попытки, стартовый период 15 с.
- `depends_on` с условием `service_healthy`: `robot-core` запускается только после перехода `robot-ros2` в `healthy`.
- `restart: unless-stopped`: при падении процесса внутри контейнера Docker перезапускает контейнер (проверено: `RestartCount` 0 → 1). После ручной остановки контейнер не поднимается — это ожидаемое поведение.
- Docker не перезапускает контейнер только из-за статуса `unhealthy`: healthcheck нужен для порядка запуска и диагностики.
- Автозапуск: юнит `robot-platform.service` (systemd, `Type=oneshot`, `RemainAfterExit=yes`) вызывает `scripts/start.sh` и `scripts/stop.sh` и требует `docker.service`. Профили оборудования юнит берёт из `/etc/default/robot-platform`. Устанавливает юнит `scripts/install-service.sh`.

## 7. Профили оборудования

| Профиль | Как включить | Что добавляет | Требование |
| --- | --- | --- | --- |
| GPU | `GPU=1` | `runtime: nvidia`, `NVIDIA_VISIBLE_DEVICES=all`, `NVIDIA_DRIVER_CAPABILITIES=all` | NVIDIA Container Toolkit на хосте |
| Устройства | `DEVICES=1` | `/dev/ttyUSB0`, `/dev/ttyACM0`, `/dev/video0`, группы `dialout` и `video` | устройства подключены к хосту |

По умолчанию оба профиля выключены, и платформа работает на машине без GPU и без устройств. На реальном оборудовании профили не проверялись.

## 8. Мультиплатформенность

- `scripts/build-multiarch.sh` собирает все три образа под `linux/amd64` и `linux/arm64` с тегом `1.0.0-multiarch` и проверяет запуск каждой архитектуры.
- На машине `aarch64` образ `amd64` запускается через эмуляцию QEMU. Это подтверждает архитектуру образа, но не драйверы, GPU и периферию Jetson.
- Версии стека и проверенного хоста собраны в `config/platform-versions.yaml`.
