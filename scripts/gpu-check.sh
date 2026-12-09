#!/usr/bin/env bash
# Проверка доступа к GPU NVIDIA из контейнера.
#   ./scripts/gpu-check.sh
# На машине без NVIDIA GPU скрипт завершится с понятным сообщением.

source "$(dirname "$0")/lib.sh"

require_docker

if command -v nvidia-smi >/dev/null 2>&1; then
    log "Хост: драйвер NVIDIA найден"
    nvidia-smi -L || true
else
    log "Хост: nvidia-smi не найден — драйвер NVIDIA не установлен"
fi

runtimes="$(docker info --format '{{json .Runtimes}}')"
case "$runtimes" in
    *nvidia*)
        log "Docker: runtime nvidia зарегистрирован"
        ;;
    *)
        die "Docker: runtime nvidia не зарегистрирован. Установи NVIDIA Container Toolkit (на Jetson входит в JetPack)"
        ;;
esac

image="ai-robot/applications:${IMAGE_TAG}"
image_exists "$image" || die "нет образа $image. Сначала выполни ./scripts/build.sh"

log "Контейнер: nvidia-smi из образа $image"
docker run --rm --runtime nvidia \
    -e NVIDIA_VISIBLE_DEVICES=all \
    -e NVIDIA_DRIVER_CAPABILITIES=all \
    "$image" nvidia-smi \
    || die "контейнер не получил доступ к GPU"

if [ "$GPU" = 1 ] && [ -n "$(compose ps -q robot-core)" ]; then
    log "Сервис robot-core: nvidia-smi"
    compose_exec robot-core nvidia-smi || die "robot-core не видит GPU"
fi

log "GPU доступен из контейнера"
