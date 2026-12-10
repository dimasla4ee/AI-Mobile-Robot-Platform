# Отчёт об испытаниях платформы robot-platform

Дата: 2026-12-09 22:19:46 UTC
Хост: Ubuntu 24.04.5 LTS, aarch64, ядро 6.8.0-151-generic
Docker: 29.10.1, Compose: 5.8.1
Тег образов: 1.0.0, коммит: 6927ae1
Профили: GPU=0, DEVICES=0

| Результат | Группа | Проверка | Детали |
| --- | --- | --- | --- |
| PASS | Запуск платформы | Запуск платформы одной командой (scripts/start.sh) |  |
| PASS | Образы | Образ ai-robot/base:1.0.0 собран |  |
| PASS | Образы | Образ ai-robot/ros2:1.0.0 собран |  |
| PASS | Образы | Образ ai-robot/applications:1.0.0 собран |  |
| PASS | Образы | Архитектура ai-robot/base совпадает с хостом |  |
| PASS | Образы | Архитектура ai-robot/ros2 совпадает с хостом |  |
| PASS | Образы | Архитектура ai-robot/applications совпадает с хостом |  |
| PASS | Образы | Базовый образ: Ubuntu 24.04 и ROS 2 Jazzy |  |
| PASS | Образы | В контейнере работает непривилегированный пользователь |  |
| PASS | Образы | Образ applications: rclpy и PyYAML импортируются |  |
| PASS | Образы | Multi-arch: linux/amd64 запускается (x86_64) |  |
| PASS | Образы | Multi-arch: linux/arm64 запускается (aarch64) |  |
| PASS | Compose и контейнеры | Конфигурация Compose корректна |  |
| PASS | Compose и контейнеры | robot-core ждёт healthy robot-ros2 |  |
| PASS | Compose и контейнеры | Профиль GPU подключает runtime: nvidia |  |
| PASS | Compose и контейнеры | Контейнер robot-ros2 запущен |  |
| PASS | Compose и контейнеры | Healthcheck robot-ros2: healthy |  |
| PASS | Compose и контейнеры | Restart policy robot-ros2 |  |
| PASS | Compose и контейнеры | Сеть robot-ros2: host |  |
| PASS | Compose и контейнеры | IPC robot-ros2: host |  |
| PASS | Compose и контейнеры | init robot-ros2 |  |
| PASS | Compose и контейнеры | Том data подключён в robot-ros2 |  |
| PASS | Compose и контейнеры | Том logs подключён в robot-ros2 |  |
| PASS | Compose и контейнеры | Конфигурация robot.yaml подключена в robot-ros2 |  |
| PASS | Compose и контейнеры | ROS_DOMAIN_ID в robot-ros2 |  |
| PASS | Compose и контейнеры | Контейнер robot-core запущен |  |
| PASS | Compose и контейнеры | Healthcheck robot-core: healthy |  |
| PASS | Compose и контейнеры | Restart policy robot-core |  |
| PASS | Compose и контейнеры | Сеть robot-core: host |  |
| PASS | Compose и контейнеры | IPC robot-core: host |  |
| PASS | Compose и контейнеры | init robot-core |  |
| PASS | Compose и контейнеры | Том data подключён в robot-core |  |
| PASS | Compose и контейнеры | Том logs подключён в robot-core |  |
| PASS | Compose и контейнеры | Конфигурация robot.yaml подключена в robot-core |  |
| PASS | Compose и контейнеры | ROS_DOMAIN_ID в robot-core |  |
| SKIP | Compose и контейнеры | GPU: доступ из контейнера | нет NVIDIA Container Toolkit |
| PASS | ROS 2 | Проба ROS 2 выполнена |  |
| PASS | ROS 2 | Узел /listener запущен |  |
| PASS | ROS 2 | Узел /talker запущен |  |
| PASS | ROS 2 | Топик /chatter: издателей 1 |  |
| PASS | ROS 2 | Топик /chatter: подписчиков 1 |  |
| PASS | ROS 2 | Обмен сообщениями между контейнерами: получено 3, пример: Hello World: 1022 |  |
| PASS | Восстановление и сохранность | Падение процесса в robot-core: контейнер перезапущен (RestartCount 0 → 1) |  |
| PASS | Восстановление и сохранность | Ручная остановка robot-core |  |
| PASS | Восстановление и сохранность | После ручной остановки restart policy не срабатывает |  |
| PASS | Восстановление и сохранность | Восстановление: scripts/start.sh поднял robot-core |  |
| PASS | Восстановление и сохранность | Данные сохраняются после пересоздания контейнеров |  |
| PASS | Восстановление и сохранность | Файл data/probe-20261209-221933.txt виден в новом контейнере |  |
| PASS | Восстановление и сохранность | Конфигурация robot.yaml доступна в контейнере |  |
| PASS | Восстановление и сохранность | Конфигурация robot.yaml доступна только для чтения |  |
| PASS | Восстановление и сохранность | systemd: юнит robot-platform включён |  |
| PASS | Восстановление и сохранность | systemd: юнит robot-platform активен |  |

Итог: PASS — 51, FAIL — 0, SKIP — 1
