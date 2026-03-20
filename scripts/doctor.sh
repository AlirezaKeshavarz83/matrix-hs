#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd curl
require_cmd jq
require_cmd openssl

compose_cmd ps
curl -fsS "${PUBLIC_BASEURL%/}/_matrix/client/versions" | jq '.'
curl -fsS "${PUBLIC_BASEURL%/}/_matrix/federation/v1/version" | jq '.'
curl -fsS "${PUBLIC_BASEURL%/}/.well-known/matrix/client" | jq '.'
curl -fsS "${PUBLIC_BASEURL%/}/.well-known/matrix/server" | jq '.'

if [[ "${ADMIN_UI_BASIC_AUTH_ENABLED}" == "true" ]]; then
  code="$(curl -s -o /dev/null -w '%{http_code}' "${PUBLIC_BASEURL%/}${ADMIN_UI_PATH}")"
  [[ "${code}" == "401" ]] || die "/admin/ is expected to challenge with 401, got $(log_value "${code}")."
  if curl -s -D - -o /dev/null "${PUBLIC_BASEURL%/}/_synapse/admin/v2/users?from=0&limit=1" | grep -qi '^www-authenticate: Basic '; then
    die "/_synapse/admin/ must not be protected by NGINX basic auth."
  fi
fi

[[ -f "${CERTS_DIR}/fullchain.pem" ]] || die "Runtime certificate is missing: $(log_value "${CERTS_DIR}/fullchain.pem")"
openssl x509 -in "${CERTS_DIR}/fullchain.pem" -noout -subject -issuer >/dev/null
grep -q "realm=${TURN_REALM}" "${CONFIG_DIR}/coturn/turnserver.conf" || die "TURN realm mismatch."
grep -q "external-ip=${TURN_PUBLIC_IP}" "${CONFIG_DIR}/coturn/turnserver.conf" || die "TURN external IP mismatch."

log_success "Doctor checks passed."
