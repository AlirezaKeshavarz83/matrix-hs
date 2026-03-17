#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env

[[ -n "${TOKEN:-}" ]] || die "Set TOKEN=<registration token>."
admin_auth_curl DELETE "/_synapse/admin/v1/registration_tokens/${TOKEN}" >/dev/null
log "Revoked token ${TOKEN}"
