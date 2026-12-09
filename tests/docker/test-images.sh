#!/usr/bin/env bash
# Тесты образов: наличие, архитектура, базовая ОС и ROS 2, пользователь, multi-arch.

source "$(dirname "$0")/../lib.sh"

require_docker
section "Образы"

for name in "${IMAGES[@]}"; do
    image="ai-robot/${name}:${IMAGE_TAG}"
    if image_exists "$image"; then
        pass "Образ $image собран"
    else
        fail "Образ $image собран" "нет образа — выполни ./scripts/build.sh"
    fi
done

case "$(uname -m)" in
    x86_64) host_arch=amd64 ;;
    aarch64 | arm64) host_arch=arm64 ;;
    *) host_arch="$(uname -m)" ;;
esac

for name in "${IMAGES[@]}"; do
    arch="$(docker image inspect -f '{{.Architecture}}' "ai-robot/${name}:${IMAGE_TAG}" 2>/dev/null)"
    assert_eq "Архитектура ai-robot/${name} совпадает с хостом" "$host_arch" "$arch"
done

info="$(docker run --rm --pull=never --entrypoint bash "ai-robot/base:${IMAGE_TAG}" \
    -c 'source /etc/os-release; printf "%s %s" "$VERSION_ID" "$ROS_DISTRO"' 2>/dev/null)"
assert_eq "Базовый образ: Ubuntu 24.04 и ROS 2 Jazzy" "24.04 jazzy" "$info"

user="$(docker run --rm --pull=never --entrypoint id "ai-robot/base:${IMAGE_TAG}" -un 2>/dev/null)"
assert_eq "В контейнере работает непривилегированный пользователь" "robot" "$user"

imports="$(docker run --rm --pull=never "ai-robot/applications:${IMAGE_TAG}" \
    python3 -c 'import rclpy, yaml; print("ok")' 2>/dev/null)"
assert_eq "Образ applications: rclpy и PyYAML импортируются" "ok" "$imports"

multi="ai-robot/ros2:${IMAGE_TAG}-multiarch"
for platform in linux/amd64 linux/arm64; do
    out="$(docker run --rm --pull=never --platform "$platform" "$multi" /entrypoint.sh uname -m 2>&1)"
    case "$platform:$out" in
        linux/amd64:x86_64 | linux/arm64:aarch64)
            pass "Multi-arch: $platform запускается ($out)"
            ;;
        *"exec format error"*)
            skip "Multi-arch: $platform запускается" "нет эмуляции $platform (binfmt)"
            ;;
        *"Unable to find image"* | *"No such image"*)
            skip "Multi-arch: $platform запускается" "нет образа $multi — собери ./scripts/build-multiarch.sh"
            ;;
        *)
            fail "Multi-arch: $platform запускается" "${out:-нет вывода}"
            ;;
    esac
done

finish
