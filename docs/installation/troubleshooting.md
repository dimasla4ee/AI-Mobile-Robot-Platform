# Диагностика

Симптомы и решения, которые встретились при разработке платформы. Команды выполняются из корня репозитория.

## 1. Контейнеры запущены, но `listener` не видит `talker`

Симптом: в логах `robot-core` есть `Publishing`, в логах `robot-ros2` пусто, топика `/chatter` нет.

Причина: Fast DDS передаёт данные между узлами одного хоста через разделяемую память `/dev/shm`, а у каждого контейнера она своя.

Решение: у обоих сервисов в `docker/docker-compose.yml` указано `ipc: host`. Убирать его нельзя. Замена на `FASTRTPS_BUILTIN_TRANSPORTS=UDPv4` на этой машине не сработала.

## 2. `exec /entrypoint.sh: exec format error`

Причины две:

- Файл `docker/ros2/entrypoint.sh` не распознан как скрипт, например из-за переводов строк CRLF после клонирования в Windows. Решение: сохранить файл с переводами строк LF и пересобрать образ.
- Запускается образ другой архитектуры, а эмуляция не зарегистрирована. Решение: `sudo apt-get install -y qemu-user-static && sudo systemctl restart systemd-binfmt`.

## 3. `docker compose down` выполняется около 10 секунд

Причина: `SIGTERM` уходит в PID 1, который не обрабатывает сигнал, и Docker ждёт таймаут.

Решение: `init: true` у обоих сервисов.

## 4. `ModuleNotFoundError: No module named 'rclpy'`

Причина: `docker compose exec` запускает команду без ENTRYPOINT образа, поэтому окружение ROS 2 не загружено.

Решение: вызывать через `/entrypoint.sh`:

```sh
docker compose -f docker/docker-compose.yml exec -T robot-ros2 /entrypoint.sh python3 -c 'import rclpy; print("ok")'
```

То же относится к healthcheck.

## 5. `IndentationError: unexpected indent` в пробе ROS 2

Причина: многострочный Python-код передаётся в `python3 -c` с отступом.

Решение: выполнять его через `textwrap.dedent`, как в `scripts/status.sh`.

## 6. Контейнер сразу становится `unhealthy`

Причина: healthcheck ищет узел, которого нет в этом контейнере.

Диагностика:

```sh
docker inspect -f '{{json .State.Health}}' robot-core
```

Решение: проверять узел своего сервиса: `robot-ros2` — `listener`, `robot-core` — `talker`.

## 7. Контейнер не перезапускается после `docker kill` или `docker stop`

После `docker stop` это ожидаемое поведение: restart policy не применяется к ручной остановке. После `docker kill` контейнер тоже остался остановленным, причина не установлена.

Решение:

```sh
./scripts/start.sh
# или
sudo systemctl restart robot-platform
```

Падение процесса внутри контейнера restart policy перезапускает — это проверяет тест.

## 8. `unknown or invalid runtime name: nvidia`

Причина: включён профиль GPU на машине без NVIDIA Container Toolkit.

Решение: запускать без `GPU=1`. На Jetson или в WSL 2 установить NVIDIA Container Toolkit и перезапустить Docker.

## 9. Контейнер не запускается с `DEVICES=1`

Причина: указанного в `docker/docker-compose.devices.yml` устройства нет на хосте.

Диагностика: `ls /dev/ttyUSB* /dev/ttyACM* /dev/video*`.

Решение: исправить список устройств под робота или запускать без `DEVICES=1`.

## 10. Тест Multi-arch помечается SKIP: «нет эмуляции»

Причина: регистрация эмуляции сбрасывается после перезагрузки.

Решение: `sudo apt-get install -y qemu-user-static && sudo systemctl restart systemd-binfmt`.

## 11. `ros2 node list` зависает внутри контейнера

В `status.sh` и healthcheck эта команда не используется: вместо неё работает проба на `rclpy` с таймаутом.

Если в `/dev/shm` остались старые файлы Fast DDS от прежних запусков, платформа может не увидеть узлы. Очистка выполняется при остановленной платформе:

```sh
./scripts/stop.sh
rm -f /dev/shm/fastrtps_* /dev/shm/sem.fastrtps_*
./scripts/start.sh
```

## 12. Юнит systemd не запускает платформу

Диагностика:

```sh
systemctl status robot-platform --no-pager
journalctl -u robot-platform -n 50 --no-pager
```

Частые причины: не собраны образы (`./scripts/build.sh`), Docker не запущен, в `/etc/default/robot-platform` включён профиль, которого нет на машине.

## 13. `Unable to find image ... locally`

Причина: образ не собран. Тесты запускают контейнеры с `--pull=never` и не скачивают образы.

Решение: `./scripts/build.sh`.