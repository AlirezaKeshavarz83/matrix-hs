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
assert_env_present TURN_PUBLIC_IP

[[ -f "${TLS_SOURCE_CERT}" ]] || die "TLS certificate file not found: $(log_value "${TLS_SOURCE_CERT}"). Place the certificate there and rerun make install."
[[ -f "${TLS_SOURCE_KEY}" ]] || die "TLS key file not found: $(log_value "${TLS_SOURCE_KEY}"). Place the private key there and rerun make install."
[[ "${PUBLIC_BASEURL}" == "https://${SERVER_NAME}/" ]] || die "PUBLIC_BASEURL must match $(log_value "https://${SERVER_NAME}/")"

cert_pubkey="$(openssl x509 -in "${TLS_SOURCE_CERT}" -pubkey -noout | openssl pkey -pubin -outform PEM 2>/dev/null)" || die "Unable to read public key from certificate."
key_pubkey="$(openssl pkey -in "${TLS_SOURCE_KEY}" -pubout -outform PEM 2>/dev/null)" || die "Unable to read private key. Check format and permissions."
[[ "${cert_pubkey}" == "${key_pubkey}" ]] || die "TLS cert and key do not match."

for port in "${NGINX_HTTP_PORT}" "${NGINX_HTTPS_PORT}" "${NGINX_FEDERATION_PORT}" 3478 5349; do
  if ss -ltn | awk -v port="${port}" 'NR > 1 { split($4, a, ":"); if (a[length(a)] == port) found = 1 } END { exit found ? 0 : 1 }'; then
    die "Port $(log_value "${port}") is already in use."
  fi
done

if ss -lun | awk '{print $5}' | grep -Eo ':[0-9]+' | tr -d ':' | awk -v min="${TURN_MIN_PORT}" -v max="${TURN_MAX_PORT}" '$1 >= min && $1 <= max { found = 1 } END { exit found ? 0 : 1 }'; then
  die "A UDP port in the TURN relay range $(log_value "${TURN_MIN_PORT}-${TURN_MAX_PORT}") is already in use."
fi

if ! timedatectl status | grep -q "System clock synchronized: yes"; then
  log_warn "System clock is not synchronized. TLS, package operations, and federation may fail until time sync is fixed."
fi

if command -v docker >/dev/null 2>&1; then
  docker info >/dev/null 2>&1 || die "Docker daemon is not reachable."
  docker compose version >/dev/null 2>&1 || die "docker compose is unavailable."
fi

log_success "Preflight checks passed."
