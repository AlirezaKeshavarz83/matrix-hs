#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root
require_cmd openssl

[[ -f "${REPO_ROOT}/.env" ]] || die "Missing ${REPO_ROOT}/.env"
touch "${SECRETS_ENV}"
chmod 0600 "${SECRETS_ENV}"

generate_secret() {
  openssl rand -hex 32
}

ensure_secret() {
  local key="$1"
  local current
  current="$(get_env_value "${SECRETS_ENV}" "${key}")"
  if [[ -z "${current}" ]]; then
    set_env_value "${SECRETS_ENV}" "${key}" "$(generate_secret)"
    log_info "Generated $(log_value "${key}")"
  fi
}

ensure_secret POSTGRES_PASSWORD
ensure_secret MACAROON_SECRET_KEY
ensure_secret FORM_SECRET
ensure_secret REGISTRATION_SHARED_SECRET
ensure_secret TURN_SHARED_SECRET
ensure_secret ADMIN_UI_BASIC_AUTH_PASSWORD
ensure_secret ADMIN_PASSWORD
