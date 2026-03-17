#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd jq

uses="${USES:-1}"
expiry_ts="${EXPIRY_TS_MS:-}"
if [[ -z "${expiry_ts}" && -n "${EXPIRES_DAYS:-}" ]]; then
  expiry_ts="$(( ($(date +%s) + (EXPIRES_DAYS * 86400)) * 1000 ))"
fi

payload="$(jq -cn \
  --argjson uses "${uses}" \
  --arg expiry "${expiry_ts}" \
  'if $expiry == "" then {uses_allowed: $uses} else {uses_allowed: $uses, expiry_time: ($expiry|tonumber)} end')"

admin_auth_curl POST "/_synapse/admin/v1/registration_tokens/new" "${payload}" | jq -r '.token'
