#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root

if [[ "${1:-}" == "--status" ]]; then
  compose_cmd ps
  exit 0
fi

compose_cmd up -d
log_success "Compose stack started."
