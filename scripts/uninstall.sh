#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root

compose_cmd down || true
systemctl disable --now matrix-stack.service || true
rm -f /etc/systemd/system/matrix-stack.service
systemctl daemon-reload

log_success "Uninstalled matrix-hs service wiring. Data under $(log_value "${MATRIX_ROOT}") was left in place."
