#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

run_init_config() {
  if [[ -f "${REPO_ROOT}/.env" ]]; then
    die "${REPO_ROOT}/.env already exists. Remove it and run \`make init-config\` again."
  fi

  log "=== init-config: create minimal .env ==="

  local server_name public_ip

  server_name="$(prompt_value "Matrix domain" "example.com")"
  public_ip="$(prompt_value "Public IP" "203.0.113.10")"

  cat > "${REPO_ROOT}/.env" <<EOF
SERVER_NAME=${server_name}
TURN_PUBLIC_IP=${public_ip}
EOF

  log_success "Created ${REPO_ROOT}/.env"
  log_info "Next: run $(log_value 'sudo make install')."
}

run_init_config
