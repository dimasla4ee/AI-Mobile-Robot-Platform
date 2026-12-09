#!/usr/bin/env bash
# Общие функции тестов платформы robot-platform.
# Тесты не прерываются на первой ошибке: каждая проверка печатает PASS, FAIL или SKIP.

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$TESTS_DIR/.." && pwd)"

source "$ROOT_DIR/scripts/lib.sh"
set +e

RESULTS_FILE="${RESULTS_FILE:-}"
CURRENT_GROUP="Общие"
FAILURES=0
HEALTH_TIMEOUT="${HEALTH_TIMEOUT:-60}"     # ожидание healthy, с
RESTART_TIMEOUT="${RESTART_TIMEOUT:-30}"   # ожидание перезапуска, с

section() {
    CURRENT_GROUP="$1"
    printf '\n--- %s ---\n' "$1"
}

record() {
    [ -n "$RESULTS_FILE" ] || return 0
    printf '%s\t%s\t%s\t%s\n' "$1" "$CURRENT_GROUP" "$2" \
        "$(printf '%s' "${3:-}" | tr '\n\t' '  ')" >> "$RESULTS_FILE"
}

pass() {
    printf '[PASS] %s\n' "$1"
    record PASS "$1" "${2:-}"
}

fail() {
    printf '[FAIL] %s\n' "$1"
    if [ -n "${2:-}" ]; then
        printf '       %s\n' "$2"
    fi
    record FAIL "$1" "${2:-}"
    FAILURES=$((FAILURES + 1))
}

skip() {
    printf '[SKIP] %s\n' "$1"
    if [ -n "${2:-}" ]; then
        printf '       %s\n' "$2"
    fi
    record SKIP "$1" "${2:-}"
}

# assert_eq <название> <ожидаемое> <фактическое>
assert_eq() {
    if [ "$2" = "$3" ]; then
        pass "$1"
    else
        fail "$1" "ожидалось: $2, получено: ${3:-<пусто>}"
    fi
}

# assert_ok <название> <команда...>
assert_ok() {
    local name="$1" output
    shift
    if output="$("$@" 2>&1)"; then
        pass "$name"
    else
        fail "$name" "команда не выполнилась: $* (${output%%$'\n'*})"
    fi
}

# assert_line <название> <текст> <строка>
assert_line() {
    if printf '%s\n' "$2" | grep -qxF -- "$3"; then
        pass "$1"
    else
        fail "$1" "нет строки: $3"
    fi
}

# assert_match <название> <текст> <шаблон grep -E>
assert_match() {
    if printf '%s\n' "$2" | grep -qE -- "$3"; then
        pass "$1"
    else
        fail "$1" "не найдено: $3"
    fi
}

container_state() {
    docker inspect -f '{{.State.Status}}' "$1" 2>/dev/null
}

container_health() {
    docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$1" 2>/dev/null
}

# wait_healthy <контейнер> [таймаут_с]
wait_healthy() {
    local container="$1" timeout="${2:-$HEALTH_TIMEOUT}" i
    for ((i = 0; i < timeout; i++)); do
        [ "$(container_health "$container")" = healthy ] && return 0
        sleep 1
    done
    return 1
}

finish() {
    printf '\nПровалено проверок: %d\n' "$FAILURES"
    [ "$FAILURES" -eq 0 ]
}
