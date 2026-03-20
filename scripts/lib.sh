#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
if [[ -f "${DEFAULT_REPO_ROOT}/versions.env" ]]; then
  REPO_ROOT="${DEFAULT_REPO_ROOT}"
else
  REPO_ROOT=""
fi
if [[ -z "${REPO_ROOT}" && "${SCRIPT_DIR}" == /opt/matrix/bin* ]]; then
  MATRIX_ROOT="${MATRIX_ROOT:-$(cd "${SCRIPT_DIR}/.." && pwd)}"
else
  MATRIX_ROOT="${MATRIX_ROOT:-/opt/matrix}"
fi
COMPOSE_FILE="${MATRIX_ROOT}/docker-compose.yml"
COMPOSE_ENV="${MATRIX_ROOT}/.env"
CONFIG_DIR="${MATRIX_ROOT}/config"
DATA_DIR="${MATRIX_ROOT}/data"
CERTS_DIR="${MATRIX_ROOT}/certs"
TLS_SOURCE_DIR="${TLS_SOURCE_DIR:-/etc/matrix/certs}"
TLS_SOURCE_CERT="${TLS_SOURCE_CERT:-${TLS_SOURCE_DIR}/fullchain.pem}"
TLS_SOURCE_KEY="${TLS_SOURCE_KEY:-${TLS_SOURCE_DIR}/privkey.pem}"
AUTH_DIR="${MATRIX_ROOT}/auth"
BIN_DIR="${MATRIX_ROOT}/bin"
LOGS_DIR="${MATRIX_ROOT}/logs"
SECRETS_ENV="${REPO_ROOT}/.secrets.env"
LOCAL_STATE_ROOT="${REPO_ROOT:-${DEFAULT_REPO_ROOT}}"
GEN_CERTS_STATE="${LOCAL_STATE_ROOT}/.gen-certs.env"

# Color helpers
NO_COLOR="${NO_COLOR:-}"
if [[ -t 2 && -z "${NO_COLOR}" ]]; then
  COLOR_ON=1
else
  COLOR_ON=0
fi

colorize() {
  local style="$1"; shift
  local text="$*"
  if [[ "${COLOR_ON}" -eq 1 ]]; then
    printf '\033[%sm%s\033[0m' "${style}" "${text}"
  else
    printf '%s' "${text}"
  fi
}

colorize_inline() {
  local style="$1"; shift
  local text="$*"
  if [[ "${COLOR_ON}" -eq 1 ]]; then
    printf '\033[%sm%s' "${style}" "${text}"
  else
    printf '%s' "${text}"
  fi
}

COLOR_RESET=''
if [[ "${COLOR_ON}" -eq 1 ]]; then
  COLOR_RESET=$'\033[0m'
fi

log_info() {
  printf '%s%s%s\n' "$(colorize_inline '36' '[matrix-hs] INFO: ')" "$*" "${COLOR_RESET}"
}

log_success() {
  printf '%s%s%s\n' "$(colorize_inline '32' '[matrix-hs] SUCCESS: ')" "$*" "${COLOR_RESET}"
}

log_warn() {
  printf '%s%s%s\n' "$(colorize_inline '33' '[matrix-hs] WARNING: ')" "$*" "${COLOR_RESET}" >&2
}

log_error() {
  printf '%s%s%s\n' "$(colorize_inline '31' '[matrix-hs] ERROR: ')" "$*" "${COLOR_RESET}" >&2
}

log_debug() {
  if [[ "${DEBUG:-}" == '1' ]]; then
    printf '%s%s%s\n' "$(colorize_inline '35' '[matrix-hs] DEBUG: ')" "$*" "${COLOR_RESET}"
  fi
}

log_section() {
  printf '%s\n' "$(colorize '34' "$*")"
}

log_key_value() {
  local key="$1"; shift
  local value="$*"
  printf '%s %s%s\n' "$(colorize_inline '97' "${key}:")" "$(colorize_inline '96' "${value}")" "${COLOR_RESET}"
}

log_value() {
  colorize_inline '96' "$*"
}

log_default() {
  colorize_inline '90' "$*"
}

log() {
  log_info "$*"
}

warn() {
  log_warn "$*"
}

die() {
  log_error "$*"
  exit 1
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "Missing required command: $1"
}

shell_quote_env() {
  printf '%q' "$1"
}

ensure_root() {
  if [[ "${EUID}" -ne 0 ]]; then
    die "Run this command as root or via sudo."
  fi
}

load_env() {
  if [[ -n "${REPO_ROOT}" && -f "${REPO_ROOT}/.env" ]]; then
    local file
    for file in "${REPO_ROOT}/.env" "${SECRETS_ENV}" "${REPO_ROOT}/versions.env"; do
      [[ "${file}" == "${SECRETS_ENV}" && ! -f "${file}" ]] && continue
      [[ -f "${file}" ]] || die "Missing required file: ${file}"
      set -a
      # shellcheck disable=SC1090
      source "${file}"
      set +a
    done
  elif [[ -f "${COMPOSE_ENV}" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "${COMPOSE_ENV}"
    set +a
    if [[ -n "${REPO_ROOT}" && -f "${REPO_ROOT}/versions.env" ]]; then
      set -a
      # shellcheck disable=SC1090
      source "${REPO_ROOT}/versions.env"
      set +a
    fi
  else
    die "Missing required runtime env file: ${COMPOSE_ENV}"
  fi
  apply_defaults
  export_config_env
}

apply_defaults() {
  : "${TZ:=UTC}"
  : "${NGINX_HTTP_PORT:=80}"
  : "${NGINX_HTTPS_PORT:=443}"
  : "${NGINX_FEDERATION_PORT:=8448}"
  : "${SYNAPSE_HTTP_PORT:=8008}"
  : "${POSTGRES_DB:=synapse}"
  : "${POSTGRES_USER:=synapse}"
  : "${POSTGRES_PORT:=5432}"
  : "${POSTGRES_INITDB_ARGS:=--locale=C --encoding=UTF8}"
  : "${SYNAPSE_REPORT_STATS:=no}"
  : "${SYNAPSE_ENABLE_REGISTRATION:=true}"
  : "${SYNAPSE_REGISTRATION_REQUIRES_TOKEN:=true}"
  : "${SYNAPSE_ALLOW_GUEST_ACCESS:=false}"
  : "${SYNAPSE_ENABLE_FEDERATION:=true}"
  : "${SYNAPSE_ENABLE_MEDIA_REPO:=true}"
  : "${TURN_MIN_PORT:=49160}"
  : "${TURN_MAX_PORT:=49200}"
  : "${ADMIN_LOCALPART:=admin}"
  : "${ADMIN_DISPLAY_NAME:=Server Admin}"
  : "${ADMIN_UI_ENABLED:=true}"
  : "${ADMIN_UI_PATH:=/admin/}"
  : "${ADMIN_UI_BASIC_AUTH_ENABLED:=true}"
  : "${ADMIN_UI_BASIC_AUTH_USER:=adminpanel}"
  : "${ADMIN_UI_IP_ALLOWLIST:=}"
  : "${ELEMENT_WEB_BRAND:=Matrix}"
  : "${RESTRICTED_NETWORK_MODE:=false}"
  : "${APT_MIRROR:=}"
  : "${DOCKER_REGISTRY_MIRROR:=}"
  : "${IMAGE_REGISTRY_PREFIX:=}"

  if [[ -n "${SERVER_NAME:-}" ]]; then
    : "${PUBLIC_BASEURL:=https://${SERVER_NAME}/}"
    : "${TURN_REALM:=${SERVER_NAME}}"
    : "${ELEMENT_WEB_DEFAULT_HS_URL:=https://${SERVER_NAME}}"
    : "${SYNAPSE_ADMIN_HOMESERVER:=https://${SERVER_NAME}}"
  fi

  : "${ELEMENT_WEB_DEFAULT_IS_URL:=}"
}

export_config_env() {
  export \
    SERVER_NAME \
    PUBLIC_BASEURL \
    TZ \
    NGINX_HTTP_PORT \
    NGINX_HTTPS_PORT \
    NGINX_FEDERATION_PORT \
    SYNAPSE_HTTP_PORT \
    POSTGRES_DB \
    POSTGRES_USER \
    POSTGRES_PASSWORD \
    POSTGRES_PORT \
    POSTGRES_INITDB_ARGS \
    SYNAPSE_REPORT_STATS \
    SYNAPSE_ENABLE_REGISTRATION \
    SYNAPSE_REGISTRATION_REQUIRES_TOKEN \
    SYNAPSE_ALLOW_GUEST_ACCESS \
    SYNAPSE_ENABLE_FEDERATION \
    SYNAPSE_ENABLE_MEDIA_REPO \
    MACAROON_SECRET_KEY \
    FORM_SECRET \
    REGISTRATION_SHARED_SECRET \
    TURN_SHARED_SECRET \
    TURN_PUBLIC_IP \
    TURN_REALM \
    TURN_MIN_PORT \
    TURN_MAX_PORT \
    ADMIN_LOCALPART \
    ADMIN_PASSWORD \
    ADMIN_DISPLAY_NAME \
    ADMIN_UI_ENABLED \
    ADMIN_UI_PATH \
    ADMIN_UI_BASIC_AUTH_ENABLED \
    ADMIN_UI_BASIC_AUTH_USER \
    ADMIN_UI_BASIC_AUTH_PASSWORD \
    ADMIN_UI_IP_ALLOWLIST \
    ELEMENT_WEB_DEFAULT_HS_URL \
    ELEMENT_WEB_DEFAULT_IS_URL \
    ELEMENT_WEB_BRAND \
    SYNAPSE_ADMIN_HOMESERVER \
    RESTRICTED_NETWORK_MODE \
    APT_MIRROR \
    DOCKER_REGISTRY_MIRROR \
    IMAGE_REGISTRY_PREFIX
}

set_env_value() {
  local file="$1"
  local key="$2"
  local value="$3"
  local tmp
  local encoded
  encoded="$(shell_quote_env "${value}")"
  tmp="$(mktemp)"
  awk -F= -v key="${key}" -v value="${encoded}" '
    BEGIN { updated = 0 }
    $1 == key { print key "=" value; updated = 1; next }
    { print $0 }
    END {
      if (updated == 0) {
        print key "=" value
      }
    }
  ' "${file}" > "${tmp}"
  mv "${tmp}" "${file}"
}

get_env_value() {
  local file="$1"
  local key="$2"
  awk -F= -v key="${key}" '$1 == key { sub(/^[^=]*=/, "", $0); print $0; exit }' "${file}"
}

persist_local_state_value() {
  local file="$1"
  local key="$2"
  local value="$3"

  touch "${file}"
  set_env_value "${file}" "${key}" "${value}"
  if [[ -n "${SUDO_UID:-}" && -n "${SUDO_GID:-}" ]]; then
    chown "${SUDO_UID}:${SUDO_GID}" "${file}"
  fi
  chmod 0644 "${file}"
}

persist_env_value() {
  local key="$1"
  local value="$2"
  local target_file=""

  if [[ -f "${COMPOSE_ENV}" ]]; then
    set_env_value "${COMPOSE_ENV}" "${key}" "${value}"
  fi

  if [[ -n "${REPO_ROOT}" && -f "${REPO_ROOT}/.env" ]]; then
    case "${key}" in
      POSTGRES_PASSWORD|MACAROON_SECRET_KEY|FORM_SECRET|REGISTRATION_SHARED_SECRET|TURN_SHARED_SECRET|ADMIN_UI_BASIC_AUTH_PASSWORD|ADMIN_PASSWORD)
        target_file="${SECRETS_ENV}"
        touch "${target_file}"
        chmod 0600 "${target_file}"
        ;;
      *)
        target_file="${REPO_ROOT}/.env"
        ;;
    esac
    set_env_value "${target_file}" "${key}" "${value}"
  fi

  export "${key}=${value}"
}

prompt_value() {
  local prompt="$1"
  local default_value="${2:-}"
  local reply

  if [[ ! -t 0 ]]; then
    printf '%s' "${default_value}"
    return
  fi

  if [[ -n "${default_value}" ]]; then
    read -r -p "${prompt} [$(log_default "${default_value}")${COLOR_RESET}]: " reply
    printf '%s' "${reply:-${default_value}}"
  else
    read -r -p "${prompt}: " reply
    printf '%s' "${reply}"
  fi
}

prompt_secret_value() {
  local prompt="$1"
  local current_value="${2:-}"
  local reply
  local confirm

  if [[ ! -t 0 ]]; then
    printf '%s' "${current_value}"
    return
  fi

  if [[ -n "${current_value}" ]]; then
    read -r -s -p "${prompt} [$(log_default 'leave blank to keep current')${COLOR_RESET}]: " reply
    printf '\n' >&2
    if [[ -z "${reply}" ]]; then
      printf '%s' "${current_value}"
      return
    fi
  else
    read -r -s -p "${prompt}: " reply
    printf '\n' >&2
    [[ -n "${reply}" ]] || die "${prompt} is required."
  fi

  read -r -s -p "Confirm ${prompt}: " confirm
  printf '\n' >&2
  [[ "${reply}" == "${confirm}" ]] || die "${prompt} confirmation did not match."
  printf '%s' "${reply}"
}

prefix_image() {
  local image="$1"
  if [[ -z "${IMAGE_REGISTRY_PREFIX:-}" ]]; then
    printf '%s\n' "${image}"
    return
  fi
  local trimmed="${IMAGE_REGISTRY_PREFIX%/}"
  if [[ "${image}" == */* ]]; then
    printf '%s/%s\n' "${trimmed}" "${image#*/}"
  else
    printf '%s/%s\n' "${trimmed}" "${image}"
  fi
}

export_effective_images() {
  export SYNAPSE_IMAGE_EFFECTIVE
  export POSTGRES_IMAGE_EFFECTIVE
  export COTURN_IMAGE_EFFECTIVE
  export NGINX_IMAGE_EFFECTIVE
  export ELEMENT_WEB_IMAGE_EFFECTIVE
  export SYNAPSE_ADMIN_IMAGE_EFFECTIVE

  if [[ -n "${SYNAPSE_IMAGE_EFFECTIVE:-}" && -n "${POSTGRES_IMAGE_EFFECTIVE:-}" && -n "${COTURN_IMAGE_EFFECTIVE:-}" && -n "${NGINX_IMAGE_EFFECTIVE:-}" && -n "${ELEMENT_WEB_IMAGE_EFFECTIVE:-}" && -n "${SYNAPSE_ADMIN_IMAGE_EFFECTIVE:-}" ]]; then
    return
  fi

  SYNAPSE_IMAGE_EFFECTIVE="$(prefix_image "${SYNAPSE_IMAGE}")"
  POSTGRES_IMAGE_EFFECTIVE="$(prefix_image "${POSTGRES_IMAGE}")"
  COTURN_IMAGE_EFFECTIVE="$(prefix_image "${COTURN_IMAGE}")"
  NGINX_IMAGE_EFFECTIVE="$(prefix_image "${NGINX_IMAGE}")"
  ELEMENT_WEB_IMAGE_EFFECTIVE="$(prefix_image "${ELEMENT_WEB_IMAGE}")"
  SYNAPSE_ADMIN_IMAGE_EFFECTIVE="$(prefix_image "${SYNAPSE_ADMIN_IMAGE}")"
}

compose_cmd() {
  load_env
  export_effective_images
  docker compose --project-name matrix-hs --env-file "${COMPOSE_ENV}" -f "${COMPOSE_FILE}" "$@"
}

assert_env_present() {
  local name="$1"
  [[ -n "${!name:-}" ]] || die "Required env var ${name} is empty."
}

admin_auth_curl() {
  local method="$1"
  local path="$2"
  local data="${3:-}"
  local token
  token="$(get_admin_access_token)"
  if [[ -n "${data}" ]]; then
    curl -fsS -X "${method}" \
      -H "Authorization: Bearer ${token}" \
      -H "Content-Type: application/json" \
      --data "${data}" \
      "${PUBLIC_BASEURL%/}${path}"
  else
    curl -fsS -X "${method}" \
      -H "Authorization: Bearer ${token}" \
      "${PUBLIC_BASEURL%/}${path}"
  fi
}

get_admin_access_token() {
  load_env
  assert_env_present ADMIN_PASSWORD
  local payload
  payload="$(jq -cn \
    --arg type "m.login.password" \
    --arg user "${ADMIN_LOCALPART}" \
    --arg password "${ADMIN_PASSWORD}" \
    '{type: $type, identifier: {type: "m.id.user", user: $user}, password: $password}')"
  curl -fsS \
    -H "Content-Type: application/json" \
    --data "${payload}" \
    "${PUBLIC_BASEURL%/}/_matrix/client/v3/login" | jq -r '.access_token'
}
