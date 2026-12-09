#!/usr/bin/env bash
# Мультиплатформенная сборка образов: linux/amd64 и linux/arm64.
# Результат попадает в локальное хранилище с тегами <IMAGE_TAG>-multiarch.
# Для эмуляции второй архитектуры нужен binfmt:
#   docker run --privileged --rm tonistiigi/binfmt --install amd64

source "$(dirname "$0")/lib.sh"

BUILDER="${BUILDER:-default}"
PLATFORMS="${PLATFORMS:-linux/amd64,linux/arm64}"
TAG="${IMAGE_TAG}-multiarch"

require_docker
docker buildx version >/dev/null 2>&1 || die "не найден Docker Buildx"
cd "$ROOT_DIR"

log "Сборка ai-robot/base:${TAG} (${PLATFORMS})"
docker buildx build --builder "$BUILDER" --platform "$PLATFORMS" \
    --build-arg VERSION="$IMAGE_TAG" \
    --build-arg HOST_UID="$(id -u)" \
    --build-arg HOST_GID="$(id -g)" \
    -t "ai-robot/base:${TAG}" \
    -f docker/base/Dockerfile docker/base --load

log "Сборка ai-robot/ros2:${TAG} (${PLATFORMS})"
docker buildx build --builder "$BUILDER" --platform "$PLATFORMS" \
    --build-arg VERSION="$IMAGE_TAG" \
    --build-arg BASE_IMAGE="ai-robot/base:${TAG}" \
    -t "ai-robot/ros2:${TAG}" \
    -f docker/ros2/Dockerfile . --load

log "Сборка ai-robot/applications:${TAG} (${PLATFORMS})"
docker buildx build --builder "$BUILDER" --platform "$PLATFORMS" \
    --build-arg VERSION="$IMAGE_TAG" \
    --build-arg BASE_IMAGE="ai-robot/ros2:${TAG}" \
    -t "ai-robot/applications:${TAG}" \
    -f docker/applications/Dockerfile . --load

log "Проверка запуска обеих архитектур"
for platform in linux/amd64 linux/arm64; do
    printf '%s: ' "$platform"
    docker run --rm --platform "$platform" "ai-robot/ros2:${TAG}" /entrypoint.sh uname -m
done

log "Готово. Образы:"
for name in base ros2 applications; do
    docker image ls --tree "ai-robot/${name}:${TAG}"
done
