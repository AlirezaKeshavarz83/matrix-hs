#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd jq

user_localpart="${USER_LOCALPART:-}"
user_display_name="${USER_DISPLAY_NAME:-}"
user_password="${USER_PASSWORD:-}"

if [[ -t 0 ]]; then
  user_localpart="$(prompt_value "User username (localpart)" "${user_localpart}")"
  user_display_name="$(prompt_value "User display name" "${user_display_name}")"
  user_password="$(prompt_secret_value "User password" "${user_password}")"
fi

[[ -n "${user_localpart}" ]] || die "USER_LOCALPART is required."
[[ -n "${user_password}" ]] || die "USER_PASSWORD is required."

user_id="$(printf '@%s:%s' "${user_localpart}" "${SERVER_NAME}")"
encoded_user_id="$(printf '%s' "${user_id}" | jq -sRr @uri)"

payload="$(jq -cn \
  --arg password "${user_password}" \
  --arg displayname "${user_display_name}" \
  'if $displayname == "" then
      {password: $password, admin: false, deactivated: false}
    else
      {password: $password, admin: false, deactivated: false, displayname: $displayname}
    end')"

admin_auth_curl PUT "/_synapse/admin/v2/users/${encoded_user_id}" "${payload}" >/dev/null

log_success "User account $(log_value "${user_id}") created."
