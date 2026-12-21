#!/usr/bin/env bash
set -euo pipefail

IMAGE="${APP_IMAGE:-ghcr.io/joaopedrocs/synapsrs:latest}"
ROLLBACK_IMAGE="${ROLLBACK_IMAGE:-synapsrs-rollback:previous}"
CONTAINER_NAME="${CONTAINER_NAME:-synapsrs-app}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMPOSE_FILE="${COMPOSE_FILE:-${SCRIPT_DIR}/docker-compose.yml}"
STATE_DIR="${STATE_DIR:-/var/lib/synapsrs}"
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1:3000/health}"
HEALTH_ATTEMPTS="${HEALTH_ATTEMPTS:-15}"
HEALTH_INTERVAL_SECONDS="${HEALTH_INTERVAL_SECONDS:-1}"

wait_for_health() {
    local attempt
    for attempt in $(seq 1 "${HEALTH_ATTEMPTS}"); do
        if curl -fsS --max-time 2 "${HEALTH_URL}" >/dev/null 2>&1; then
            return 0
        fi
        sleep "${HEALTH_INTERVAL_SECONDS}"
    done
    return 1
}

mkdir -p "${STATE_DIR}"

docker pull --quiet "${IMAGE}" >/dev/null

new_id="$(docker image inspect --format '{{.Id}}' "${IMAGE}")"
current_id="$(docker inspect --format '{{.Image}}' "${CONTAINER_NAME}" 2>/dev/null || true)"

if [[ "${new_id}" == "${current_id}" ]]; then
    exit 0
fi

failed_file="${STATE_DIR}/failed_id"
if [[ -f "${failed_file}" ]] && [[ "$(cat "${failed_file}")" == "${new_id}" ]]; then
    echo "skipping known-bad image ${new_id}"
    exit 0
fi

echo "deploying ${IMAGE} (${new_id}), current=${current_id:-none}"

if [[ -n "${current_id}" ]]; then
    docker tag "${current_id}" "${ROLLBACK_IMAGE}"
fi

APP_IMAGE="${IMAGE}" docker compose -f "${COMPOSE_FILE}" up -d --pull never --remove-orphans

if wait_for_health; then
    rm -f "${failed_file}"
    if [[ -n "${current_id}" ]]; then
        printf '%s\n' "${current_id}" > "${STATE_DIR}/previous_id"
    fi
    docker image prune -f >/dev/null
    echo "deploy succeeded: ${new_id}"
    exit 0
fi

echo "health check failed for ${new_id}" >&2
printf '%s\n' "${new_id}" > "${failed_file}"

if [[ -n "${current_id}" ]]; then
    echo "rolling back to ${ROLLBACK_IMAGE} (${current_id})" >&2
    APP_IMAGE="${ROLLBACK_IMAGE}" docker compose -f "${COMPOSE_FILE}" up -d --pull never --remove-orphans
    if wait_for_health; then
        echo "rollback succeeded: ${current_id}" >&2
    else
        echo "rollback health check failed: ${current_id}" >&2
    fi
fi

exit 1
