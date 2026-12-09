#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

require_docker

ROS2_PROBE='
    import time
    import rclpy

    rclpy.init()
    node = rclpy.create_node("_status_probe")
    time.sleep(2)

    print("Узлы:")
    for name, namespace in sorted(node.get_node_names_and_namespaces()):
        if not name.startswith("_"):
            print((namespace.rstrip("/") + "/" + name))

    print("Топики:")
    for topic, _types in sorted(node.get_topic_names_and_types()):
        print("{}  (издателей: {}, подписчиков: {})".format(
            topic, node.count_publishers(topic), node.count_subscribers(topic)))

    node.destroy_node()
    rclpy.shutdown()
'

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

pad() {
    printf '%s%*s' "$1" $(( $2 - ${#1} )) ''
}

row() {
    pad "$1" 12
    pad "$2" 28
    pad "$3" 10
    pad "$4" 8
    printf '%s\n' "$5"
}

echo "Платформа robot-platform, версия образов: ${IMAGE_TAG}"
echo "Время: $(date '+%Y-%m-%d %H:%M:%S')"

echo
echo "=== Контейнеры ==="
ids="$(compose ps -aq)"
if [ -z "$ids" ]; then
    echo "Контейнеры не созданы. Запусти ./scripts/start.sh"
else
    row ИМЯ ОБРАЗ СОСТОЯНИЕ HEALTH ВРЕМЯ
    for id in $ids; do
        read -r name image state health started < <(
            docker inspect -f '{{.Name}} {{.Config.Image}} {{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{else}}—{{end}} {{.State.StartedAt}}' "$id"
        ) || die "не удалось прочитать состояние контейнера $id"

        if [ "$state" = running ]; then
            uptime="$(uptime_of "$started" || echo '—')"
        else
            uptime="—"
        fi
        row "${name#/}" "$image" "$state" "$health" "$uptime"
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
    compose_exec robot-ros2 /entrypoint.sh python3 -c \
        'import sys, textwrap; exec(textwrap.dedent(sys.argv[1]))' "$ROS2_PROBE" 2>&1 | sed 's/^/    /' \
        || echo "    не удалось получить статус ROS 2"
fi
