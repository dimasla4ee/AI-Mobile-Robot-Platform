#!/usr/bin/env bash
# Тесты восстановления и сохранности: падение процесса, ручная остановка,
# пересоздание контейнеров, автозапуск systemd.

source "$(dirname "$0")/../lib.sh"

require_docker
section "Восстановление и сохранность"

if [ "$(container_state robot-core)" != running ]; then
    fail "Подготовка" "контейнер robot-core не запущен"
    finish
    exit $?
fi

# 1. Падение процесса внутри контейнера: срабатывает restart policy
before="$(docker inspect -f '{{.RestartCount}}' robot-core 2>/dev/null || echo 0)"
compose_exec robot-core pkill -f demo_nodes_cpp >/dev/null 2>&1

restarted=0
count="$before"
for ((i = 0; i < RESTART_TIMEOUT; i++)); do
    count="$(docker inspect -f '{{.RestartCount}}' robot-core 2>/dev/null || echo 0)"
    if [ "$count" -gt "$before" ]; then
        restarted=1
        break
    fi
    sleep 1
done

if [ "$restarted" = 1 ] && wait_healthy robot-core; then
    pass "Падение процесса в robot-core: контейнер перезапущен (RestartCount $before → $count)"
else
    fail "Падение процесса в robot-core: контейнер перезапущен" \
        "RestartCount: $before → $count, состояние: $(container_state robot-core), health: $(container_health robot-core)"
fi

# 2. Ручная остановка контейнера и восстановление через scripts/start.sh
docker stop robot-core >/dev/null 2>&1
assert_eq "Ручная остановка robot-core" "exited" "$(container_state robot-core)"
sleep 5
assert_eq "После ручной остановки restart policy не срабатывает" "exited" "$(container_state robot-core)"

if "$ROOT_DIR/scripts/start.sh" >/dev/null 2>&1 && wait_healthy robot-core; then
    pass "Восстановление: scripts/start.sh поднял robot-core"
else
    fail "Восстановление: scripts/start.sh поднял robot-core" \
        "состояние: $(container_state robot-core), health: $(container_health robot-core)"
fi

# 3. Сохранность данных и конфигурации после пересоздания контейнеров
probe="probe-$(date '+%Y%m%d-%H%M%S').txt"
compose_exec robot-core sh -c "printf 'probe\n' > /data/$probe" >/dev/null 2>&1

"$ROOT_DIR/scripts/stop.sh" >/dev/null 2>&1
"$ROOT_DIR/scripts/start.sh" >/dev/null 2>&1

if [ -f "$ROOT_DIR/data/$probe" ]; then
    pass "Данные сохраняются после пересоздания контейнеров"
else
    fail "Данные сохраняются после пересоздания контейнеров" "нет файла data/$probe на хосте"
fi

if wait_healthy robot-core && compose_exec robot-core test -f "/data/$probe"; then
    pass "Файл data/$probe виден в новом контейнере"
else
    fail "Файл data/$probe виден в новом контейнере"
fi
rm -f "$ROOT_DIR/data/$probe"

if compose_exec robot-core test -r /etc/robot/robot.yaml; then
    pass "Конфигурация robot.yaml доступна в контейнере"
else
    fail "Конфигурация robot.yaml доступна в контейнере"
fi

if compose_exec robot-core sh -c 'echo x > /etc/robot/robot.yaml' >/dev/null 2>&1; then
    fail "Конфигурация robot.yaml доступна только для чтения" "запись прошла успешно"
else
    pass "Конфигурация robot.yaml доступна только для чтения"
fi

# 4. Автозапуск systemd
if systemctl cat robot-platform.service >/dev/null 2>&1; then
    assert_eq "systemd: юнит robot-platform включён" "enabled" \
        "$(systemctl is-enabled robot-platform.service 2>/dev/null)"
    assert_eq "systemd: юнит robot-platform активен" "active" \
        "$(systemctl is-active robot-platform.service 2>/dev/null)"
else
    skip "systemd: автозапуск" "юнит не установлен — sudo ./scripts/install-service.sh"
fi

finish
