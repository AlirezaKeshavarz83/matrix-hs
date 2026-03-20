#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root

compose_cmd pull
if [[ "${1:-}" == "--pull-only" ]]; then
  exit 0
fi

compose_cmd up -d
log_success "Images pulled and stack refreshed."
