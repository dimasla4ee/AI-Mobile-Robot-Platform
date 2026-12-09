#!/usr/bin/env bash

source "$(dirname "$0")/lib.sh"

require_docker

follow=true
lines=100
service=""

while [ $# -gt 0 ]; do
    case "$1" in
        --no-follow)
            follow=false
            ;;
        --tail)
            [ $# -ge 2 ] || die "--tail требует число"
            lines="$2"
            shift
            ;;
        -h|--help)
            echo "Использование: ./scripts/logs.sh [сервис] [--tail N] [--no-follow]"
            exit 0
            ;;
        -*)
            die "неизвестный аргумент: $1"
            ;;
        *)
            service="$1"
            ;;
    esac
    shift
done

args=(logs --tail "$lines")
if [ "$follow" = true ]; then
    args+=(--follow)
fi
if [ -n "$service" ]; then
    args+=("$service")
fi

compose "${args[@]}"