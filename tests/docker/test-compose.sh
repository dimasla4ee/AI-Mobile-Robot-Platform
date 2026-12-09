#!/usr/bin/env bash
# Тесты Compose и контейнеров: конфигурация, запуск, healthcheck, restart policy, сеть, тома.

source "$(dirname "$0")/../lib.sh"

require_docker
section "Compose и контейнеры"

assert_ok "Конфигурация Compose корректна" compose config --quiet

config="$(compose config 2>/dev/null)"
assert_match "robot-core ждёт healthy robot-ros2" "$config" 'condition: service_healthy'

gpu_config="$(docker compose -f "$COMPOSE_FILE" -f "$ROOT_DIR/docker/docker-compose.gpu.yml" config 2>/dev/null)"
assert_match "Профиль GPU подключает runtime: nvidia" "$gpu_config" 'runtime: nvidia'

domain="$(sed -n 's/^ROS_DOMAIN_ID=//p' "$ROOT_DIR/config/environment.env")"

for container in "${SERVICES[@]}"; do
    assert_eq "Контейнер $container запущен" "running" "$(container_state "$container")"

    if wait_healthy "$container"; then
        pass "Healthcheck $container: healthy"
    else
        fail "Healthcheck $container: healthy" "состояние: $(container_health "$container")"
    fi

    assert_eq "Restart policy $container" "unless-stopped" \
        "$(docker inspect -f '{{.HostConfig.RestartPolicy.Name}}' "$container" 2>/dev/null)"
    assert_eq "Сеть $container: host" "host" \
        "$(docker inspect -f '{{.HostConfig.NetworkMode}}' "$container" 2>/dev/null)"
    assert_eq "IPC $container: host" "host" \
        "$(docker inspect -f '{{.HostConfig.IpcMode}}' "$container" 2>/dev/null)"
    assert_eq "init $container" "true" \
        "$(docker inspect -f '{{.HostConfig.Init}}' "$container" 2>/dev/null)"

    mounts="$(docker inspect -f '{{range .Mounts}}{{.Source}}|{{.Destination}}|{{.RW}}{{"\n"}}{{end}}' "$container" 2>/dev/null)"
    assert_line "Том data подключён в $container" "$mounts" "$ROOT_DIR/data|/data|true"
    assert_line "Том logs подключён в $container" "$mounts" "$ROOT_DIR/logs|/logs|true"
    assert_line "Конфигурация robot.yaml подключена в $container" "$mounts" \
        "$ROOT_DIR/config/robot.yaml|/etc/robot/robot.yaml|false"

    env="$(docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$container" 2>/dev/null)"
    assert_line "ROS_DOMAIN_ID в $container" "$env" "ROS_DOMAIN_ID=$domain"
done

runtimes="$(docker info --format '{{json .Runtimes}}' 2>/dev/null)"
case "$runtimes" in
    *nvidia*)
        if "$ROOT_DIR/scripts/gpu-check.sh" >/dev/null 2>&1; then
            pass "GPU: nvidia-smi работает в контейнере"
        else
            fail "GPU: nvidia-smi работает в контейнере" "подробности: ./scripts/gpu-check.sh"
        fi
        ;;
    *)
        skip "GPU: доступ из контейнера" "нет NVIDIA Container Toolkit"
        ;;
esac

finish
