#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root
load_env

require_cmd curl
require_cmd apt-get

. /etc/os-release
[[ "${ID}" == "ubuntu" && "${VERSION_ID}" == "24.04" ]] || die "Ubuntu 24.04 is required."

configure_apt_mirror() {
  local mirror="$1"
  local sources_file="/etc/apt/sources.list.d/ubuntu.sources"
  local backup_file="${sources_file}.matrix-hs.bak"
  local codename="${UBUNTU_CODENAME:-$(lsb_release -cs)}"

  rm -f /etc/apt/sources.list.d/matrix-hs-mirror.list /etc/apt/sources.list.d/matrix-hs-bootstrap-mirror.list

  if [[ -f "${sources_file}" && ! -f "${backup_file}" ]]; then
    cp -n "${sources_file}" "${backup_file}" 2>/dev/null || true
  fi

  if [[ -f "${backup_file}" ]]; then
    cp "${backup_file}" "${sources_file}"
  else
    cat > "${sources_file}" <<EOF
Types: deb
URIs: http://archive.ubuntu.com/ubuntu
Suites: ${codename} ${codename}-updates ${codename}-backports
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg

Types: deb
URIs: http://security.ubuntu.com/ubuntu
Suites: ${codename}-security
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
EOF
  fi

  [[ -n "${mirror}" ]] || return 0

  local mirror_root="${mirror%/}"
  sed -i \
    -e "s|^URIs: .*$|URIs: ${mirror_root}/ubuntu|g" \
    "${sources_file}"
}

configure_docker_daemon() {
  mkdir -p "${TLS_SOURCE_DIR}"
  chmod 0755 "${TLS_SOURCE_DIR}"

  mkdir -p /etc/docker
  if [[ -n "${DOCKER_REGISTRY_MIRROR:-}" ]]; then
    cat > /etc/docker/daemon.json <<EOF
{
  "registry-mirrors": ["${DOCKER_REGISTRY_MIRROR}"]
}
EOF
  elif [[ ! -f /etc/docker/daemon.json ]]; then
    cat > /etc/docker/daemon.json <<EOF
{}
EOF
  fi
}

configure_firewall() {
  if ! command -v ufw >/dev/null 2>&1; then
    return 0
  fi
  ufw allow "${NGINX_HTTP_PORT}/tcp"
  ufw allow "${NGINX_HTTPS_PORT}/tcp"
  ufw allow "${NGINX_FEDERATION_PORT}/tcp"
  ufw allow 3478/tcp
  ufw allow 3478/udp
  ufw allow 5349/tcp
  ufw allow "${TURN_MIN_PORT}:${TURN_MAX_PORT}/udp"
}

configure_apt_mirror "${APT_MIRROR:-}"

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl jq openssl ufw gettext-base apache2-utils gnupg lsb-release software-properties-common docker.io docker-compose-v2

configure_docker_daemon
systemctl daemon-reload
systemctl enable docker
systemctl restart docker
docker compose version >/dev/null 2>&1 || die "docker compose is unavailable after package installation."
configure_firewall

log_success "Host dependencies installed."
log_info "Place TLS files at $(log_value "${TLS_SOURCE_CERT}") and $(log_value "${TLS_SOURCE_KEY}"), or use $(log_value 'make send-certs') and $(log_value 'make install-certs') before rerunning $(log_value 'make install') if preflight fails."
