#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

require_docker
log "Остановка сервисов"
compose down