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
  [[ "${code}" == "401" ]] || die "/admin/ is expected to challenge with 401, got ${code}."
  code="$(curl -s -o /dev/null -w '%{http_code}' "${PUBLIC_BASEURL%/}/_synapse/admin/v1/users")"
  [[ "${code}" == "401" ]] || die "/_synapse/admin/ is expected to challenge with 401, got ${code}."
fi

openssl x509 -in "${TLS_CERT_PATH}" -noout -subject -issuer >/dev/null
grep -q "realm=${TURN_REALM}" "${CONFIG_DIR}/coturn/turnserver.conf" || die "TURN realm mismatch."
grep -q "external-ip=${TURN_PUBLIC_IP}" "${CONFIG_DIR}/coturn/turnserver.conf" || die "TURN external IP mismatch."

log "Doctor checks passed."
