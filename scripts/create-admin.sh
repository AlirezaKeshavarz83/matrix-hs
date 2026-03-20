#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd curl
require_cmd jq
require_cmd openssl

admin_localpart="${ADMIN_LOCALPART}"
admin_display_name="${ADMIN_DISPLAY_NAME}"
admin_password="${ADMIN_PASSWORD}"

if [[ -t 0 ]]; then
  admin_localpart="$(prompt_value "Admin username (localpart)" "${ADMIN_LOCALPART}")"
  admin_display_name="$(prompt_value "Admin display name" "${ADMIN_DISPLAY_NAME}")"
  admin_password="$(prompt_secret_value "Admin password" "${ADMIN_PASSWORD}")"
fi

nonce="$(curl -fsS "${PUBLIC_BASEURL%/}/_synapse/admin/v1/register" | jq -r '.nonce')"
[[ -n "${nonce}" && "${nonce}" != "null" ]] || die "Failed to fetch Synapse registration nonce."

mac_input="${nonce}\x00${admin_localpart}\x00${admin_password}\x00admin"
mac="$(printf '%b' "${mac_input}" | openssl sha1 -hmac "${REGISTRATION_SHARED_SECRET}" | awk '{print $2}')"
payload="$(jq -cn \
  --arg nonce "${nonce}" \
  --arg username "${admin_localpart}" \
  --arg password "${admin_password}" \
  --arg displayname "${admin_display_name}" \
  --arg mac "${mac}" \
  '{nonce: $nonce, username: $username, password: $password, admin: true, displayname: $displayname, mac: $mac}')"

curl -fsS \
  -H "Content-Type: application/json" \
  --data "${payload}" \
  "${PUBLIC_BASEURL%/}/_synapse/admin/v1/register" >/dev/null

persist_env_value ADMIN_LOCALPART "${admin_localpart}"
persist_env_value ADMIN_DISPLAY_NAME "${admin_display_name}"
persist_env_value ADMIN_PASSWORD "${admin_password}"

log_success "Admin account $(log_value "${admin_localpart}") created."
