#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd curl
require_cmd jq
require_cmd openssl

basic_args=()
if [[ "${ADMIN_UI_BASIC_AUTH_ENABLED}" == "true" ]]; then
  basic_args=(-u "${ADMIN_UI_BASIC_AUTH_USER}:${ADMIN_UI_BASIC_AUTH_PASSWORD}")
fi

nonce="$(curl -fsS "${basic_args[@]}" "${PUBLIC_BASEURL%/}/_synapse/admin/v1/register" | jq -r '.nonce')"
[[ -n "${nonce}" && "${nonce}" != "null" ]] || die "Failed to fetch Synapse registration nonce."

mac_input="${nonce}\x00${ADMIN_LOCALPART}\x00${ADMIN_PASSWORD}\x00admin"
mac="$(printf '%b' "${mac_input}" | openssl sha1 -hmac "${REGISTRATION_SHARED_SECRET}" | awk '{print $2}')"
payload="$(jq -cn \
  --arg nonce "${nonce}" \
  --arg username "${ADMIN_LOCALPART}" \
  --arg password "${ADMIN_PASSWORD}" \
  --arg displayname "${ADMIN_DISPLAY_NAME}" \
  --arg mac "${mac}" \
  '{nonce: $nonce, username: $username, password: $password, admin: true, displayname: $displayname, mac: $mac}')"

curl -fsS \
  "${basic_args[@]}" \
  -H "Content-Type: application/json" \
  --data "${payload}" \
  "${PUBLIC_BASEURL%/}/_synapse/admin/v1/register" >/dev/null

log "Admin account ${ADMIN_LOCALPART} created."
