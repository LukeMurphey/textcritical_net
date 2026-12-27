#!/usr/bin/env bash
# Updates the TextCritical container on the web server and refreshes its static files.
#
# Usage: ./update_textcritical_server.sh [--migrate] [--prune]
#   --migrate  Run Django database migrations after the update
#   --prune    Remove dangling (old) images afterwards
#
# Static files: the container's entrypoint (run_server_docker.sh) copies
# /usr/src/app/media/* into /static/media on every start, and SWAG serves that
# directory. This script clears the old collected static files first so files
# removed or renamed upstream don't linger.

set -euo pipefail

COMPOSE_DIR="${COMPOSE_DIR:-/opt/containers/webserver}"
SERVICE="textcritical"
STATIC_DIR="/opt/containers/webserver/textcritical/static"
HEALTH_URL="http://localhost:8004/"

MIGRATE=false
PRUNE=false
for arg in "$@"; do
    case "$arg" in
        --migrate) MIGRATE=true ;;
        --prune)   PRUNE=true ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

cd "$COMPOSE_DIR"

old_id=$(docker compose images -q "$SERVICE" 2>/dev/null || true)

echo "==> Pulling latest image"
docker compose pull "$SERVICE"
new_id=$(docker image inspect -f '{{.Id}}' lukemurphey/textcritical:latest)

if [[ -n "$old_id" && "$new_id" == *"$old_id"* ]]; then
    echo "Image unchanged; static files will still be refreshed."
fi

echo "==> Clearing old static files in $STATIC_DIR/media/static"
# Only the collected static files are removed; 503.html is copied again on start.
if [[ -d "$STATIC_DIR/media/static" ]]; then
    rm -rf "${STATIC_DIR:?}/media/static"
fi

echo "==> Recreating container (entrypoint copies the new static files)"
docker compose up -d --force-recreate "$SERVICE"

echo "==> Waiting for the server to respond"
for i in {1..30}; do
    if curl -fsS -o /dev/null "$HEALTH_URL"; then
        echo "Server is up."
        break
    fi
    if [[ $i -eq 30 ]]; then
        echo "Server did not respond; check: docker logs $SERVICE" >&2
        exit 1
    fi
    sleep 2
done

if $MIGRATE; then
    echo "==> Running migrations"
    docker exec "$SERVICE" python /usr/src/app/manage.py migrate --noinput
fi

if [[ ! -d "$STATIC_DIR/media/static" ]]; then
    echo "WARNING: static files were not copied to $STATIC_DIR/media/static" >&2
    exit 1
fi

if $PRUNE; then
    echo "==> Pruning dangling images"
    docker image prune -f
fi

echo "==> Done. Running image: $(docker inspect -f '{{.Image}}' "$SERVICE")"
