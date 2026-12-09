#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

command -v tar >/dev/null 2>&1 || die "не найдена команда tar"

BACKUP_DIR="$ROOT_DIR/backups"
ARCHIVE="$BACKUP_DIR/robot-platform-$(date '+%Y%m%d-%H%M%S').tar.gz"

sources=()
for dir in config data; do
    [ -d "$ROOT_DIR/$dir" ] || die "нет каталога $dir в $ROOT_DIR"
    sources+=("$dir")
done

mkdir -p "$BACKUP_DIR"

log "Создание резервной копии: ${sources[*]}"
tar -C "$ROOT_DIR" -czf "$ARCHIVE" "${sources[@]}" \
    || die "не удалось создать архив $ARCHIVE"

tar -tzf "$ARCHIVE" >/dev/null \
    || die "архив повреждён: $ARCHIVE"

log "Готово: $ARCHIVE"
log "Размер: $(du -h "$ARCHIVE" | cut -f1), записей в архиве: $(tar -tzf "$ARCHIVE" | wc -l)"
