#!/usr/bin/env bash
# Приёмочные тесты платформы robot-platform.
#   ./tests/run-all.sh
# На Jetson с GPU: GPU=1 ./tests/run-all.sh
#
# Запускает платформу, прогоняет группы тестов и пишет отчёт docs/testing/test-report.md.

source "$(dirname "$0")/lib.sh"

REPORT="$ROOT_DIR/docs/testing/test-report.md"
RESULTS_FILE="$(mktemp)"
export RESULTS_FILE
trap 'rm -f "$RESULTS_FILE"' EXIT

require_docker

section "Запуск платформы"
if "$ROOT_DIR/scripts/start.sh"; then
    pass "Запуск платформы одной командой (scripts/start.sh)"
else
    fail "Запуск платформы одной командой (scripts/start.sh)" "см. вывод выше"
fi

for group in docker/test-images.sh docker/test-compose.sh ros2/test-ros2.sh integration/test-recovery.sh; do
    printf '\n=== %s ===\n' "$group"
    bash "$ROOT_DIR/tests/$group"
done

pass_count="$(grep -c '^PASS' "$RESULTS_FILE" || true)"
fail_count="$(grep -c '^FAIL' "$RESULTS_FILE" || true)"
skip_count="$(grep -c '^SKIP' "$RESULTS_FILE" || true)"

host_os="$(. /etc/os-release 2>/dev/null && printf '%s' "${PRETTY_NAME:-unknown}")"
commit="$(git -C "$ROOT_DIR" rev-parse --short HEAD 2>/dev/null || printf '—')"
compose_version="$(docker compose version --short 2>/dev/null || printf '—')"

mkdir -p "$(dirname "$REPORT")"
{
    printf '# Отчёт об испытаниях платформы robot-platform\n\n'
    printf 'Дата: %s\n' "$(date '+%Y-%m-%d %H:%M:%S %Z')"
    printf 'Хост: %s, %s, ядро %s\n' "$host_os" "$(uname -m)" "$(uname -r)"
    printf 'Docker: %s, Compose: %s\n' "$(docker --version | sed 's/^Docker version //; s/, build.*//')" "$compose_version"
    printf 'Тег образов: %s, коммит: %s\n' "$IMAGE_TAG" "$commit"
    printf 'Профили: GPU=%s, DEVICES=%s\n' "$GPU" "$DEVICES"
    printf '\n| Результат | Группа | Проверка | Детали |\n'
    printf '| --- | --- | --- | --- |\n'
    while IFS=$'\t' read -r status group name details; do
        printf '| %s | %s | %s | %s |\n' "$status" "${group//|/\\|}" "${name//|/\\|}" "${details//|/\\|}"
    done < "$RESULTS_FILE"
    printf '\nИтог: PASS — %s, FAIL — %s, SKIP — %s\n' "$pass_count" "$fail_count" "$skip_count"
} > "$REPORT"

printf '\n=== Итог ===\n'
printf 'PASS: %s  FAIL: %s  SKIP: %s\n' "$pass_count" "$fail_count" "$skip_count"
printf 'Отчёт: %s\n' "${REPORT#"$ROOT_DIR"/}"

[ "$fail_count" -eq 0 ]
