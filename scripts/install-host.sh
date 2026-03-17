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
  [[ -n "${mirror}" ]] || return 0

  local mirror_root="${mirror%/}"
  local codename="${UBUNTU_CODENAME:-$(lsb_release -cs)}"

  cat > /etc/apt/sources.list.d/matrix-hs-mirror.list <<EOF
# matrix-hs restricted-network mirror sources
deb ${mirror_root}/ubuntu ${codename} main restricted universe multiverse
deb ${mirror_root}/ubuntu ${codename}-updates main restricted universe multiverse
deb ${mirror_root}/ubuntu ${codename}-security main restricted universe multiverse
deb ${mirror_root}/ubuntu ${codename}-backports main restricted universe multiverse
EOF

  if [[ -f /etc/apt/sources.list.d/ubuntu.sources ]]; then
    cp -n /etc/apt/sources.list.d/ubuntu.sources /etc/apt/sources.list.d/ubuntu.sources.bak 2>/dev/null || true
    sed -i "s|http://archive.ubuntu.com/ubuntu|${mirror_root}/ubuntu|g" /etc/apt/sources.list.d/ubuntu.sources
    sed -i "s|http://security.ubuntu.com/ubuntu|${mirror_root}/ubuntu|g" /etc/apt/sources.list.d/ubuntu.sources
  fi

  local list
  for list in /etc/apt/sources.list /etc/apt/sources.list.d/*.list; do
    [[ -f "${list}" ]] || continue
    cp -n "${list}" "${list}.bak" 2>/dev/null || true
    sed -i "s|http://archive.ubuntu.com/ubuntu|${mirror_root}/ubuntu|g" "${list}"
    sed -i "s|http://security.ubuntu.com/ubuntu|${mirror_root}/ubuntu|g" "${list}"
  done
}

configure_docker_daemon() {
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

install_docker_compose_from_file() {
  [[ -n "${DOCKER_COMPOSE_BINARY_PATH:-}" ]] || return 1
  [[ -f "${DOCKER_COMPOSE_BINARY_PATH}" ]] || die "Docker Compose binary not found: ${DOCKER_COMPOSE_BINARY_PATH}"
  [[ -x "${DOCKER_COMPOSE_BINARY_PATH}" ]] || die "Docker Compose binary is not executable: ${DOCKER_COMPOSE_BINARY_PATH}"

  local plugin_dir
  for plugin_dir in /usr/local/lib/docker/cli-plugins /usr/lib/docker/cli-plugins /usr/libexec/docker/cli-plugins; do
    mkdir -p "${plugin_dir}"
    install -m 0755 "${DOCKER_COMPOSE_BINARY_PATH}" "${plugin_dir}/docker-compose"
  done

  docker compose version >/dev/null 2>&1 || die "docker compose is unavailable after local plugin installation."
}

ensure_docker_compose() {
  if docker compose version >/dev/null 2>&1; then
    return 0
  fi

  if [[ -n "${DOCKER_COMPOSE_BINARY_PATH:-}" ]]; then
    install_docker_compose_from_file
    return 0
  fi

  if [[ "${RESTRICTED_NETWORK_MODE:-false}" == "true" ]]; then
    die "docker compose is unavailable. Set DOCKER_COMPOSE_BINARY_PATH to a local Compose plugin binary."
  fi

  die "docker compose is unavailable. Set DOCKER_COMPOSE_BINARY_PATH or install the Compose plugin before continuing."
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

if [[ "${RESTRICTED_NETWORK_MODE:-false}" == "true" || -n "${APT_MIRROR:-}" ]]; then
  configure_apt_mirror "${APT_MIRROR:-}"
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl jq openssl ufw gettext-base apache2-utils gnupg lsb-release software-properties-common docker.io

configure_docker_daemon
systemctl daemon-reload
systemctl enable docker
systemctl restart docker
ensure_docker_compose
configure_firewall

log "Host dependencies installed."
