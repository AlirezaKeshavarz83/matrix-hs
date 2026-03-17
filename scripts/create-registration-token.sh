#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd jq

uses="${USES:-0}"
expiry_ts="${EXPIRY_TS_MS:-}"
expires_days="${EXPIRES_DAYS:-0}"

if [[ -t 0 ]]; then
  uses="$(prompt_value "Allowed uses (0 for no limit)" "${uses}")"
  expires_days="$(prompt_value "Expires in days (0 for no expiry)" "${expires_days}")"
fi

[[ "${uses}" =~ ^[0-9]+$ ]] || die "USES must be a non-negative integer."
if [[ -n "${expires_days}" ]]; then
  [[ "${expires_days}" =~ ^[0-9]+$ ]] || die "EXPIRES_DAYS must be a non-negative integer."
fi

if [[ -z "${expiry_ts}" && -n "${expires_days}" && "${expires_days}" != "0" ]]; then
  expiry_ts="$(( ($(date +%s) + (expires_days * 86400)) * 1000 ))"
fi

if [[ "${uses}" == "0" ]]; then
  uses_json="null"
else
  uses_json="${uses}"
fi

payload="$(jq -cn \
  --argjson uses "${uses_json}" \
  --arg expiry "${expiry_ts}" \
  'reduce [
      (if $uses == null then null else {uses_allowed: $uses} end),
      (if $expiry == "" then null else {expiry_time: ($expiry|tonumber)} end)
    ][] as $item ({}; if $item == null then . else . + $item end)')"

admin_auth_curl POST "/_synapse/admin/v1/registration_tokens/new" "${payload}" | jq -r '.token'
