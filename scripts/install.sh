#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

command -v docker >/dev/null 2>&1 \
    || die "не найден Docker. Установи Docker Engine: https://docs.docker.com/engine/install/ubuntu/"

docker compose version >/dev/null 2>&1 \
    || die "не установлен плагин docker compose: sudo apt-get install docker-compose-plugin"

docker info >/dev/null 2>&1 \
    || die "Docker недоступен: он не запущен (sudo systemctl start docker) или у пользователя нет прав (sudo usermod -aG docker $USER, затем перелогинься)"

log "$(docker --version)"
log "$(docker compose version)"
log "Архитектура: $(uname -m)"

if docker buildx version >/dev/null 2>&1; then
    log "Buildx: $(docker buildx version)"
else
    log "Предупреждение: нет Docker Buildx — понадобится для multi-arch сборки"
fi

if command -v qemu-aarch64-static >/dev/null 2>&1; then
    log "QEMU aarch64: найден"
else
    log "Предупреждение: нет qemu-aarch64-static — нужен для проверки ARM64-образов: sudo apt-get install qemu-user-static"
fi

for dir in data logs; do
    mkdir -p "$ROOT_DIR/$dir"
    [ -w "$ROOT_DIR/$dir" ] || die "каталог $dir недоступен для записи: $ROOT_DIR/$dir"
done
log "Каталоги data и logs готовы"

[ -d "$ROOT_DIR/ros2_ws" ] || die "нет каталога ros2_ws — без него не соберётся образ ros2"

compose config --quiet || die "ошибка в docker/docker-compose.yml или config/environment.env"
log "Конфигурация Compose корректна"

log "Сборка образов"
"$ROOT_DIR/scripts/build.sh"

log "Установка завершена"
log "Запуск платформы: $ROOT_DIR/scripts/start.sh"
log "Состояние:        $ROOT_DIR/scripts/status.sh"
