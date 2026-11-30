#!/bin/sh
set -e

mkdir -p "${DATA_DIR:-/app/data}"

if [ "$(id -u)" = "0" ] && { [ -n "$PUID" ] || [ -n "$PGID" ]; }; then
    UID_VAL="${PUID:-1000}"
    GID_VAL="${PGID:-1000}"
    chown -R "$UID_VAL:$GID_VAL" "${DATA_DIR:-/app/data}"
    exec setpriv --reuid="$UID_VAL" --regid="$GID_VAL" --clear-groups python3 /app/app.py
fi

exec python3 /app/app.py
