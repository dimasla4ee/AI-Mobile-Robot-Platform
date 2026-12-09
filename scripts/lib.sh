#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMPOSE_FILE="${ROOT_DIR}/docker/docker-compose.yml"
SERVICES=(robot-ros2 robot-core)

export IMAGE_TAG="${IMAGE_TAG:-1.0.0}"
export LC_ALL=C.UTF-8

IMAGES=(base ros2 applications)

# Профили оборудования. Включаются переменными окружения:
#   GPU=1     — NVIDIA Container Runtime (docker/docker-compose.gpu.yml)
#   DEVICES=1 — USB и последовательные порты (docker/docker-compose.devices.yml)
# По умолчанию оба выключены: платформа работает без GPU на любой машине.
GPU="${GPU:-0}"
DEVICES="${DEVICES:-0}"

COMPOSE_ARGS=(-f "$COMPOSE_FILE")
if [ "$GPU" = 1 ]; then
    COMPOSE_ARGS+=(-f "${ROOT_DIR}/docker/docker-compose.gpu.yml")
fi
if [ "$DEVICES" = 1 ]; then
    COMPOSE_ARGS+=(-f "${ROOT_DIR}/docker/docker-compose.devices.yml")
fi

log() {
    printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$*"
}

die() {
    printf 'Ошибка: %s\n' "$*" >&2
    exit 1
}

require_docker() {
    command -v docker >/dev/null 2>&1 || die "не найдена команда docker"
    docker compose version >/dev/null 2>&1 || die "не установлен плагин docker compose"
    docker info >/dev/null 2>&1 || die "демон Docker недоступен: нет прав или Docker не запущен"
}

compose() {
    docker compose "${COMPOSE_ARGS[@]}" "$@"
}

image_exists() {
    docker image inspect "$1" >/dev/null 2>&1
}

compose_exec() {
    local service="$1"
    shift
    timeout -k 5 "${EXEC_TIMEOUT:-15}" \
        docker compose "${COMPOSE_ARGS[@]}" exec -T "$service" "$@" </dev/null
}
