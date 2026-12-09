#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

require_docker
cd "$ROOT_DIR"

log "Сборка ai-robot/base:${IMAGE_TAG}"
docker build \
    --build-arg VERSION="$IMAGE_TAG" \
    --build-arg HOST_UID="$(id -u)" \
    --build-arg HOST_GID="$(id -g)" \
    -t "ai-robot/base:${IMAGE_TAG}" \
    -t ai-robot/base:dev \
    -f docker/base/Dockerfile docker/base

log "Сборка ai-robot/ros2:${IMAGE_TAG}"
docker build \
    --build-arg VERSION="$IMAGE_TAG" \
    --build-arg BASE_IMAGE="ai-robot/base:${IMAGE_TAG}" \
    -t "ai-robot/ros2:${IMAGE_TAG}" \
    -t ai-robot/ros2:dev \
    -f docker/ros2/Dockerfile .

log "Сборка ai-robot/applications:${IMAGE_TAG}"
docker build \
    --build-arg VERSION="$IMAGE_TAG" \
    --build-arg BASE_IMAGE="ai-robot/ros2:${IMAGE_TAG}" \
    -t "ai-robot/applications:${IMAGE_TAG}" \
    -t ai-robot/applications:dev \
    -f docker/applications/Dockerfile .

log "Готово. Собраны образы:"
docker images --format '{{.Repository}}:{{.Tag}}' | grep '^ai-robot/' | sort -u