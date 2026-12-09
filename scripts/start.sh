#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

require_docker

for name in "${IMAGES[@]}"; do
    image_exists "ai-robot/${name}:${IMAGE_TAG}" \
        || die "нет образа ai-robot/${name}:${IMAGE_TAG}. Необходимо выполнить: ./scripts/build.sh"
done

compose config --quiet
log "Запуск сервисов"
compose up -d
compose ps