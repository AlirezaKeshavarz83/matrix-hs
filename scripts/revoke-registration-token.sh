#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd jq

token="${TOKEN:-}"

if [[ -z "${token}" && -t 0 ]]; then
  printf 'Available registration tokens:\n'
  admin_auth_curl GET "/_synapse/admin/v1/registration_tokens" | jq
  token="$(prompt_value "Token to revoke" "")"
fi

[[ -n "${token}" ]] || die "Set TOKEN=<registration token>."
admin_auth_curl DELETE "/_synapse/admin/v1/registration_tokens/${token}" >/dev/null
log_success "Revoked token $(log_value "${token}")"
