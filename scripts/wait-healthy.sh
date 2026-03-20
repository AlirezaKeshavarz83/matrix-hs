#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root
require_cmd jq

timeout_seconds="${TIMEOUT_SECONDS:-300}"
deadline=$((SECONDS + timeout_seconds))

while (( SECONDS < deadline )); do
  unhealthy="$(compose_cmd ps --format json | jq -r 'if type == "array" then .[] else . end | select((.Health != "" and .Health != "healthy") or (.State != "running" and .State != "restarting")) | .Service' 2>/dev/null || true)"
  if [[ -z "${unhealthy}" ]]; then
    log_success "All services are healthy."
    exit 0
  fi
  sleep 5
done

die "Timed out waiting for healthy services after $(log_value "${timeout_seconds}") seconds."
