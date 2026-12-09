#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

require_docker
log "Перезапуск сервисов"
compose restart
compose ps