#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

prompt_yes_no() {
  local label="$1"
  local default=$2
  local suffix

  if [[ "$default" == "true" ]]; then
    suffix="[$(log_default 'Y')${COLOR_RESET}/n]"
  else
    suffix="[y/$(log_default 'N')${COLOR_RESET}]"
  fi

  while true; do
    read -r -p "${label} ${suffix}: " answer
    answer="${answer,,}"

    if [[ -z "$answer" ]]; then
      if [[ "$default" == "true" ]]; then
        return 0
      else
        return 1
      fi
    fi

    if [[ "$answer" =~ ^(y|yes)$ ]]; then
      return 0
    fi
    if [[ "$answer" =~ ^(n|no)$ ]]; then
      return 1
    fi

    warn "Please answer y/n."
  done
}

run_init_config() {
  if [[ -f "${REPO_ROOT}/.env" ]]; then
    die "${REPO_ROOT}/.env already exists. Remove it and run \`make init-config\` again."
  fi

  log "=== init-config: create minimal .env ==="

  local server_name public_ip apt_mirror docker_registry_mirror image_registry_prefix

  server_name="$(prompt_value "Matrix domain" "example.com")"
  public_ip="$(prompt_value "Public IP" "203.0.113.10")"
  apt_mirror=""
  docker_registry_mirror=""
  image_registry_prefix=""

  if prompt_yes_no "Set mirror values now?" true; then
    apt_mirror="$(prompt_value "APT mirror" "")"
    docker_registry_mirror="$(prompt_value "Docker registry mirror" "")"
    image_registry_prefix="$(prompt_value "Image registry prefix" "")"
  fi

  cat > "${REPO_ROOT}/.env" <<EOF
SERVER_NAME=${server_name}
TURN_PUBLIC_IP=${public_ip}

# Mirror settings
RESTRICTED_NETWORK_MODE=$( [[ -n "${apt_mirror}${docker_registry_mirror}${image_registry_prefix}" ]] && echo true || echo false )
APT_MIRROR=${apt_mirror}
DOCKER_REGISTRY_MIRROR=${docker_registry_mirror}
IMAGE_REGISTRY_PREFIX=${image_registry_prefix}
EOF

  log_success "Created ${REPO_ROOT}/.env"
  log_info "Next: run $(log_value 'sudo make install')."
}

run_init_config
