#!/usr/bin/env bash
# Установка systemd-юнита автозапуска платформы.
#
#   sudo ./scripts/install-service.sh              # без GPU и устройств
#   sudo ./scripts/install-service.sh --gpu        # с NVIDIA Container Runtime
#   sudo ./scripts/install-service.sh --devices    # с USB и последовательными портами
#   sudo ./scripts/install-service.sh --uninstall  # удалить юнит

source "$(dirname "$0")/lib.sh"

TEMPLATE="$ROOT_DIR/deploy/systemd/robot-platform.service.in"
UNIT_NAME="robot-platform.service"
UNIT_PATH="/etc/systemd/system/$UNIT_NAME"
ENV_PATH="/etc/default/robot-platform"

usage() {
    echo "Использование: sudo ./scripts/install-service.sh [--gpu] [--devices] [--uninstall]"
}

gpu=0
devices=0
uninstall=0

while [ $# -gt 0 ]; do
    case "$1" in
        --gpu)
            gpu=1
            ;;
        --devices)
            devices=1
            ;;
        --uninstall)
            uninstall=1
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            usage >&2
            die "неизвестный аргумент: $1"
            ;;
    esac
    shift
done

[ "$(id -u)" -eq 0 ] || die "запусти через sudo: sudo ./scripts/install-service.sh"
command -v systemctl >/dev/null 2>&1 || die "не найден systemctl — нужен systemd"

if [ "$uninstall" = 1 ]; then
    systemctl disable --now "$UNIT_NAME" 2>/dev/null || true
    rm -f "$UNIT_PATH" "$ENV_PATH"
    systemctl daemon-reload
    systemctl reset-failed "$UNIT_NAME" 2>/dev/null || true
    log "Юнит $UNIT_NAME удалён"
    exit 0
fi

[ -f "$TEMPLATE" ] || die "нет шаблона $TEMPLATE"
[ -x "$ROOT_DIR/scripts/start.sh" ] || die "нет исполняемого файла $ROOT_DIR/scripts/start.sh"

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
sed "s|@ROOT_DIR@|$ROOT_DIR|g" "$TEMPLATE" > "$tmp"
install -m 0644 "$tmp" "$UNIT_PATH"

{
    echo "# Профили оборудования robot-platform. Создан scripts/install-service.sh"
    if [ "$gpu" = 1 ]; then
        echo "GPU=1"
    fi
    if [ "$devices" = 1 ]; then
        echo "DEVICES=1"
    fi
} > "$ENV_PATH"

systemctl daemon-reload
systemctl enable "$UNIT_NAME"

if ! systemctl start "$UNIT_NAME"; then
    log "Юнит установлен, но платформа не запустилась"
    log "Диагностика: systemctl status $UNIT_NAME; journalctl -u $UNIT_NAME -n 50 --no-pager"
    systemctl --no-pager --lines=20 status "$UNIT_NAME" || true
    exit 1
fi

log "Автозапуск включён: $UNIT_NAME"
log "Состояние: systemctl status $UNIT_NAME"
log "Журнал:    journalctl -u $UNIT_NAME -n 50 --no-pager"
