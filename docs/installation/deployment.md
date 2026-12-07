# Развёртывание платформы
Инструкция описывает сборку, запуск и проверку платформы на машине разработки.
Все команды выполняются из корня репозитория.

Проверено на:
- Ubuntu 24.04.5 LTS x86-64
- Docker Engine 29.10.1
- Docker Compose v5.8.1
- Docker Buildx v0.39.1

## 1. Требования
- Linux x86-64 (проверено на Ubuntu 24.04.5 LTS).
- Docker Engine, плагины `docker compose` и `docker buildx`.
- Пользователь в группе `docker`.
- 5 ГБ свободного места на диске.

## 2. Получение исходников

```sh
git clone https://github.com/dimasla4ee/AI-Mobile-Robot-Platform.git
cd AI-Mobile-Robot-Platform
git checkout feature/docker-platform
```

После слияния ветки в `main` переключаться не нужно.

## 3. Сборка образов

```sh
docker build --build-arg HOST_UID="$(id -u)" --build-arg HOST_GID="$(id -g)" \
  -t ai-robot/base:1.0.0 -t ai-robot/base:dev \
  -f docker/base/Dockerfile docker/base

docker build -t ai-robot/ros2:1.0.0 -t ai-robot/ros2:dev \
  -f docker/ros2/Dockerfile .

docker build -t ai-robot/applications:1.0.0 -t ai-robot/applications:dev \
  -f docker/applications/Dockerfile .

docker images | grep ai-robot
```

`HOST_UID` и `HOST_GID` — идентификаторы пользователя. Благодаря этому файлы, которые контейнеры создают в `data/` и `logs/`, принадлежат пользователю, а не root.

Первая сборка занимает несколько минут: скачивается родительский образ `ros:jazzy-ros-base-noble`.

## 4. Проверка конфигурации

```sh
docker compose -f docker/docker-compose.yml config
```

Команда печатает итоговую конфигурацию. Если в файле ошибка или не найден `environment.env`, она сообщит об этом до запуска.

## 5. Запуск

```sh
docker compose -f docker/docker-compose.yml up -d
docker compose -f docker/docker-compose.yml ps
```

Оба контейнера должны быть в статусе `Up`.

## 6. Проверка работы

### 6.1. Обмен сообщениями

```sh
docker compose -f docker/docker-compose.yml logs --tail 5 robot-core
docker compose -f docker/docker-compose.yml logs --tail 5 robot-ros2
```

Ожидаемо: `robot-core` публикует `Hello World: N`, `robot-ros2` выводит `I heard: [Hello World: N]`.

### 6.2. Граф ROS 2

```sh
docker compose -f docker/docker-compose.yml exec robot-ros2 /entrypoint.sh ros2 node list
docker compose -f docker/docker-compose.yml exec robot-ros2 /entrypoint.sh ros2 topic list
```

Ожидаемо: узлы `/listener` и `/talker`, топики `/chatter`, `/parameter_events`, `/rosout`.

### 6.3. Переменные окружения и конфигурация

```sh
docker compose -f docker/docker-compose.yml exec robot-core env | grep -E 'ROS_DOMAIN_ID|RMW_IMPLEMENTATION|ROBOT_CONFIG'
docker compose -f docker/docker-compose.yml exec robot-core cat /etc/robot/robot.yaml
```

### 6.4. Данные переживают перезапуск

```sh
docker compose -f docker/docker-compose.yml exec robot-core sh -c 'echo "probe $(date -Is)" > /data/probe.txt'
docker compose -f docker/docker-compose.yml down
docker compose -f docker/docker-compose.yml up -d
docker compose -f docker/docker-compose.yml exec robot-core cat /data/probe.txt
```

Файл должен остаться с тем же содержимым. После проверки его можно удалить: `rm data/probe.txt`.

## 7. Остановка

```sh
docker compose -f docker/docker-compose.yml down
```

## 8. Состав системы

| Контейнер    | Образ                         | Описание                                  |
| ------------ | ----------------------------- | ----------------------------------------- |
| `robot-ros2` | `ai-robot/ros2:1.0.0`         | Базовая ROS 2-среда, запускает `listener` |
| `robot-core` | `ai-robot/applications:1.0.0` | Прикладные узлы, запускает `talker`       |

Общая конфигурация: 
- `config/environment.env`,
- `config/robot.yaml`.

Постоянные данные:
- `data/`,
- `logs/`.

## 9. Ограничения текущей версии
- Проверено только на x86-64. Сборка под ARM64 и запуск на Jetson ещё не выполнялись.
- GPU не подключён: контейнеры работают на CPU.
- Healthcheck и автоматический перезапуск не настроены.
- Скрипты управления в `scripts/` ещё не написаны, команды выполняются вручную.
- В `ros2_ws` пока нет пакетов: вместо них работают демонстрационные узлы `talker` и `listener` из `ros-jazzy-demo-nodes-cpp`.

## 10. Перенос на Jetson
Процедура ещё не проверялась. План:

1. Собрать образы под `linux/arm64` на машине разработки.
2. Передать их на Jetson: `docker save` → `scp` → `docker load`.
3. Скопировать на Jetson `docker/` и `config/`, создать `data/` и `logs/`.
4. Запустить `docker compose up -d` и выполнить проверки из раздела 6.
5. Подключить GPU через NVIDIA Container Toolkit.

Раздел будет заменён проверенной инструкцией после ARM64-сборки.