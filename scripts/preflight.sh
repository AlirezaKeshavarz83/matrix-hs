#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env

require_cmd openssl
require_cmd ss
require_cmd timedatectl

. /etc/os-release
[[ "${ID}" == "ubuntu" && "${VERSION_ID}" == "24.04" ]] || die "Ubuntu 24.04 is required."

if [[ "${EUID}" -ne 0 ]] && ! sudo -n true >/dev/null 2>&1; then
  die "Root privileges or passwordless sudo are required."
fi

assert_env_present SERVER_NAME
assert_env_present PUBLIC_BASEURL
assert_env_present TLS_CERT_PATH
assert_env_present TLS_KEY_PATH
assert_env_present TURN_PUBLIC_IP

if [[ -n "${DOCKER_COMPOSE_BINARY_PATH:-}" ]]; then
  [[ -f "${DOCKER_COMPOSE_BINARY_PATH}" ]] || die "Docker Compose binary not found: ${DOCKER_COMPOSE_BINARY_PATH}"
  [[ -x "${DOCKER_COMPOSE_BINARY_PATH}" ]] || die "Docker Compose binary is not executable: ${DOCKER_COMPOSE_BINARY_PATH}"
fi

[[ -f "${TLS_CERT_PATH}" ]] || die "TLS certificate file not found: ${TLS_CERT_PATH}"
[[ -f "${TLS_KEY_PATH}" ]] || die "TLS key file not found: ${TLS_KEY_PATH}"
[[ "${PUBLIC_BASEURL}" == "https://${SERVER_NAME}/" ]] || die "PUBLIC_BASEURL must match https://${SERVER_NAME}/"

cert_pubkey="$(openssl x509 -in "${TLS_CERT_PATH}" -pubkey -noout | openssl pkey -pubin -outform PEM 2>/dev/null)" || die "Unable to read public key from certificate."
key_pubkey="$(openssl pkey -in "${TLS_KEY_PATH}" -pubout -outform PEM 2>/dev/null)" || die "Unable to read private key. Check format and permissions."
[[ "${cert_pubkey}" == "${key_pubkey}" ]] || die "TLS cert and key do not match."

for port in "${NGINX_HTTP_PORT}" "${NGINX_HTTPS_PORT}" "${NGINX_FEDERATION_PORT}" 3478 5349; do
  if ss -ltn | awk -v port="${port}" 'NR > 1 { split($4, a, ":"); if (a[length(a)] == port) found = 1 } END { exit found ? 0 : 1 }'; then
    die "Port ${port} is already in use."
  fi
done

if ss -lun | awk '{print $5}' | grep -Eo ':[0-9]+' | tr -d ':' | awk -v min="${TURN_MIN_PORT}" -v max="${TURN_MAX_PORT}" '$1 >= min && $1 <= max { found = 1 } END { exit found ? 0 : 1 }'; then
  die "A UDP port in the TURN relay range ${TURN_MIN_PORT}-${TURN_MAX_PORT} is already in use."
fi

if ! timedatectl status | grep -q "System clock synchronized: yes"; then
  warn "System clock is not synchronized. TLS, package operations, and federation may fail until time sync is fixed."
fi

if command -v docker >/dev/null 2>&1; then
  docker info >/dev/null 2>&1 || die "Docker daemon is not reachable."
  if ! docker compose version >/dev/null 2>&1; then
    if [[ "${RESTRICTED_NETWORK_MODE:-false}" == "true" && -z "${DOCKER_COMPOSE_BINARY_PATH:-}" ]]; then
      die "Restricted-network mode requires DOCKER_COMPOSE_BINARY_PATH when docker compose is not already installed."
    fi
  fi
fi

log "Preflight checks passed."
