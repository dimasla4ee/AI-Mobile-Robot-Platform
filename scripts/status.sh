#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

require_docker

uptime_of() {
    local started="${1%%.*}Z"
    local start_epoch diff
    start_epoch="$(date -d "$started" +%s)" || return 1
    diff=$(( $(date +%s) - start_epoch ))

    local days=$(( diff / 86400 ))
    local hours=$(( diff % 86400 / 3600 ))
    local mins=$(( diff % 3600 / 60 ))
    local secs=$(( diff % 60 ))

    if [ "$days" -gt 0 ]; then
        printf '%d д %d ч %d мин' "$days" "$hours" "$mins"
    elif [ "$hours" -gt 0 ]; then
        printf '%d ч %d мин' "$hours" "$mins"
    elif [ "$mins" -gt 0 ]; then
        printf '%d мин %d с' "$mins" "$secs"
    else
        printf '%d с' "$secs"
    fi
}

echo "Платформа robot-platform, версия образов: ${IMAGE_TAG}"
echo "Время: $(date '+%Y-%m-%d %H:%M:%S')"

echo
echo "=== Контейнеры ==="
ids="$(compose ps -aq)"
if [ -z "$ids" ]; then
    echo "Контейнеры не созданы. Запусти ./scripts/start.sh"
else
    printf '%-12s %-28s %-10s %-8s %s\n' ИМЯ ОБРАЗ СОСТОЯНИЕ HEALTH ВРЕМЯ
    for id in $ids; do
        read -r name image state health started < <(
            docker inspect -f '{{.Name}} {{.Config.Image}} {{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{else}}—{{end}} {{.State.StartedAt}}' "$id"
        ) || die "не удалось прочитать состояние контейнера $id"

        if [ "$state" = running ]; then
            uptime="$(uptime_of "$started" || echo '—')"
        else
            uptime="—"
        fi
        printf '%-12s %-28s %-10s %-8s %s\n' "${name#/}" "$image" "$state" "$health" "$uptime"
    done
fi

echo
echo "=== Сервисы ==="
for service in "${SERVICES[@]}"; do
    if [ -n "$(compose ps -q "$service")" ]; then
        printf '  %-12s работает\n' "$service"
    elif [ -n "$(compose ps -aq "$service")" ]; then
        printf '  %-12s остановлен\n' "$service"
    else
        printf '  %-12s не создан\n' "$service"
    fi
done

echo
echo "=== ROS 2 ==="
if [ -z "$(compose ps -q robot-ros2)" ]; then
    echo "  Контейнер robot-ros2 не запущен, статус ROS 2 недоступен"
else
    echo "  Узлы:"
    timeout 15 compose exec -T robot-ros2 /entrypoint.sh ros2 node list 2>&1 | sed 's/^/    /' \
        || echo "    не удалось получить список узлов"
    echo "  Топики:"
    timeout 15 compose exec -T robot-ros2 /entrypoint.sh ros2 topic list 2>&1 | sed 's/^/    /' \
        || echo "    не удалось получить список топиков"
fi