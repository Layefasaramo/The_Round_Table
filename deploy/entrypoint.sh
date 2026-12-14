#!/bin/sh
set -eu

export PORT="${PORT:-8080}"
export GAME_PORT="${GAME_PORT:-8081}"

envsubst '${PORT} ${GAME_PORT}' < /etc/nginx/templates/default.conf.template > /etc/nginx/conf.d/default.conf
nginx -t
/usr/local/bin/godot --headless --path /app -- --server &
exec nginx -g 'daemon off;'
