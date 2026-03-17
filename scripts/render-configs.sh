#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root
require_cmd envsubst
require_cmd jq
require_cmd htpasswd

load_env
export_effective_images
export PUBLIC_BASEURL_ROOT="${PUBLIC_BASEURL%/}"

quote_env_value() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

mkdir -p \
  "${CONFIG_DIR}/synapse" \
  "${CONFIG_DIR}/coturn" \
  "${CONFIG_DIR}/nginx" \
  "${CONFIG_DIR}/well-known" \
  "${CONFIG_DIR}/element-web" \
  "${CONFIG_DIR}/synapse-admin"

export ADMIN_UI_PATH
case "${ADMIN_UI_PATH}" in
  /*/) ;;
  *) die "ADMIN_UI_PATH must start and end with /" ;;
esac

if [[ "${ADMIN_UI_BASIC_AUTH_ENABLED}" == "true" ]]; then
  htpasswd -bc "${AUTH_DIR}/admin.htpasswd" "${ADMIN_UI_BASIC_AUTH_USER}" "${ADMIN_UI_BASIC_AUTH_PASSWORD}" >/dev/null
  AUTH_LINES=$'auth_basic "Restricted";\n        auth_basic_user_file /etc/nginx/auth/admin.htpasswd;'
else
  : > "${AUTH_DIR}/admin.htpasswd"
  AUTH_LINES=""
fi

ALLOWLIST_LINES=""
if [[ -n "${ADMIN_UI_IP_ALLOWLIST:-}" ]]; then
  IFS=',' read -r -a cidrs <<< "${ADMIN_UI_IP_ALLOWLIST}"
  for cidr in "${cidrs[@]}"; do
    ALLOWLIST_LINES+="        allow ${cidr};"$'\n'
  done
  ALLOWLIST_LINES+="        deny all;"
fi

export ADMIN_UI_PROTECTION_SNIPPET
ADMIN_UI_PROTECTION_SNIPPET="${AUTH_LINES}"$'\n'"${ALLOWLIST_LINES}"$'\n''        limit_req zone=admin_limit burst=20 nodelay;'

install -m 0644 "${REPO_ROOT}/compose/docker-compose.yml" "${COMPOSE_FILE}"

cp "${TLS_CERT_PATH}" "${CERTS_DIR}/fullchain.pem"
cp "${TLS_KEY_PATH}" "${CERTS_DIR}/privkey.pem"
chmod 0600 "${CERTS_DIR}/privkey.pem"
chmod 0644 "${CERTS_DIR}/fullchain.pem"

envsubst '${SERVER_NAME} ${PUBLIC_BASEURL} ${SYNAPSE_ENABLE_REGISTRATION} ${SYNAPSE_REGISTRATION_REQUIRES_TOKEN} ${SYNAPSE_ALLOW_GUEST_ACCESS} ${SYNAPSE_ENABLE_MEDIA_REPO} ${SYNAPSE_REPORT_STATS} ${REGISTRATION_SHARED_SECRET} ${MACAROON_SECRET_KEY} ${FORM_SECRET} ${SYNAPSE_HTTP_PORT} ${POSTGRES_USER} ${POSTGRES_PASSWORD} ${POSTGRES_DB} ${POSTGRES_PORT} ${TURN_SHARED_SECRET}' \
  < "${REPO_ROOT}/config/synapse/homeserver.yaml.tmpl" > "${CONFIG_DIR}/synapse/homeserver.yaml"
cp "${REPO_ROOT}/config/synapse/log.config" "${CONFIG_DIR}/synapse/log.config"
envsubst '${TURN_SHARED_SECRET} ${TURN_REALM} ${TURN_PUBLIC_IP} ${TURN_MIN_PORT} ${TURN_MAX_PORT}' \
  < "${REPO_ROOT}/config/coturn/turnserver.conf.tmpl" > "${CONFIG_DIR}/coturn/turnserver.conf"
envsubst '' < "${REPO_ROOT}/config/nginx/nginx.conf.tmpl" > "${CONFIG_DIR}/nginx/nginx.conf"
envsubst '${SYNAPSE_HTTP_PORT} ${SERVER_NAME} ${ADMIN_UI_PROTECTION_SNIPPET} ${ADMIN_UI_PATH}' \
  < "${REPO_ROOT}/config/nginx/matrix.conf.tmpl" > "${CONFIG_DIR}/nginx/matrix.conf"
envsubst '${PUBLIC_BASEURL_ROOT} ${ADMIN_UI_PATH}' \
  < "${REPO_ROOT}/config/well-known/client.json.tmpl" > "${CONFIG_DIR}/well-known/client"
envsubst '${SERVER_NAME} ${NGINX_FEDERATION_PORT}' \
  < "${REPO_ROOT}/config/well-known/server.json.tmpl" > "${CONFIG_DIR}/well-known/server"
envsubst '${ELEMENT_WEB_DEFAULT_HS_URL} ${SERVER_NAME} ${ELEMENT_WEB_BRAND}' \
  < "${REPO_ROOT}/config/element-web/config.json.tmpl" > "${CONFIG_DIR}/element-web/config.json"
envsubst '${ADMIN_UI_PATH} ${SYNAPSE_ADMIN_HOMESERVER}' \
  < "${REPO_ROOT}/config/synapse-admin/config.json.tmpl" > "${CONFIG_DIR}/synapse-admin/config.json"

cat > "${COMPOSE_ENV}" <<EOF
SYNAPSE_IMAGE_EFFECTIVE="$(quote_env_value "${SYNAPSE_IMAGE_EFFECTIVE}")"
POSTGRES_IMAGE_EFFECTIVE="$(quote_env_value "${POSTGRES_IMAGE_EFFECTIVE}")"
COTURN_IMAGE_EFFECTIVE="$(quote_env_value "${COTURN_IMAGE_EFFECTIVE}")"
NGINX_IMAGE_EFFECTIVE="$(quote_env_value "${NGINX_IMAGE_EFFECTIVE}")"
ELEMENT_WEB_IMAGE_EFFECTIVE="$(quote_env_value "${ELEMENT_WEB_IMAGE_EFFECTIVE}")"
SYNAPSE_ADMIN_IMAGE_EFFECTIVE="$(quote_env_value "${SYNAPSE_ADMIN_IMAGE_EFFECTIVE}")"
SERVER_NAME="$(quote_env_value "${SERVER_NAME}")"
PUBLIC_BASEURL="$(quote_env_value "${PUBLIC_BASEURL}")"
TZ="$(quote_env_value "${TZ}")"
POSTGRES_DB="$(quote_env_value "${POSTGRES_DB}")"
POSTGRES_USER="$(quote_env_value "${POSTGRES_USER}")"
POSTGRES_PASSWORD="$(quote_env_value "${POSTGRES_PASSWORD}")"
POSTGRES_PORT="$(quote_env_value "${POSTGRES_PORT}")"
POSTGRES_INITDB_ARGS="$(quote_env_value "${POSTGRES_INITDB_ARGS}")"
NGINX_HTTP_PORT="$(quote_env_value "${NGINX_HTTP_PORT}")"
NGINX_HTTPS_PORT="$(quote_env_value "${NGINX_HTTPS_PORT}")"
NGINX_FEDERATION_PORT="$(quote_env_value "${NGINX_FEDERATION_PORT}")"
SYNAPSE_HTTP_PORT="$(quote_env_value "${SYNAPSE_HTTP_PORT}")"
TURN_MIN_PORT="$(quote_env_value "${TURN_MIN_PORT}")"
TURN_MAX_PORT="$(quote_env_value "${TURN_MAX_PORT}")"
ADMIN_UI_PATH="$(quote_env_value "${ADMIN_UI_PATH}")"
ADMIN_UI_BASIC_AUTH_ENABLED="$(quote_env_value "${ADMIN_UI_BASIC_AUTH_ENABLED}")"
ADMIN_UI_BASIC_AUTH_USER="$(quote_env_value "${ADMIN_UI_BASIC_AUTH_USER}")"
ADMIN_UI_BASIC_AUTH_PASSWORD="$(quote_env_value "${ADMIN_UI_BASIC_AUTH_PASSWORD}")"
ADMIN_UI_IP_ALLOWLIST="$(quote_env_value "${ADMIN_UI_IP_ALLOWLIST}")"
ADMIN_LOCALPART="$(quote_env_value "${ADMIN_LOCALPART}")"
ADMIN_PASSWORD="$(quote_env_value "${ADMIN_PASSWORD}")"
ADMIN_DISPLAY_NAME="$(quote_env_value "${ADMIN_DISPLAY_NAME}")"
MACAROON_SECRET_KEY="$(quote_env_value "${MACAROON_SECRET_KEY}")"
FORM_SECRET="$(quote_env_value "${FORM_SECRET}")"
REGISTRATION_SHARED_SECRET="$(quote_env_value "${REGISTRATION_SHARED_SECRET}")"
TURN_SHARED_SECRET="$(quote_env_value "${TURN_SHARED_SECRET}")"
TURN_PUBLIC_IP="$(quote_env_value "${TURN_PUBLIC_IP}")"
TURN_REALM="$(quote_env_value "${TURN_REALM}")"
SYNAPSE_REPORT_STATS="$(quote_env_value "${SYNAPSE_REPORT_STATS}")"
SYNAPSE_ENABLE_REGISTRATION="$(quote_env_value "${SYNAPSE_ENABLE_REGISTRATION}")"
SYNAPSE_REGISTRATION_REQUIRES_TOKEN="$(quote_env_value "${SYNAPSE_REGISTRATION_REQUIRES_TOKEN}")"
SYNAPSE_ALLOW_GUEST_ACCESS="$(quote_env_value "${SYNAPSE_ALLOW_GUEST_ACCESS}")"
SYNAPSE_ENABLE_FEDERATION="$(quote_env_value "${SYNAPSE_ENABLE_FEDERATION}")"
SYNAPSE_ENABLE_MEDIA_REPO="$(quote_env_value "${SYNAPSE_ENABLE_MEDIA_REPO}")"
ELEMENT_WEB_DEFAULT_HS_URL="$(quote_env_value "${ELEMENT_WEB_DEFAULT_HS_URL}")"
ELEMENT_WEB_DEFAULT_IS_URL="$(quote_env_value "${ELEMENT_WEB_DEFAULT_IS_URL}")"
ELEMENT_WEB_BRAND="$(quote_env_value "${ELEMENT_WEB_BRAND}")"
SYNAPSE_ADMIN_HOMESERVER="$(quote_env_value "${SYNAPSE_ADMIN_HOMESERVER}")"
RESTRICTED_NETWORK_MODE="$(quote_env_value "${RESTRICTED_NETWORK_MODE}")"
APT_MIRROR="$(quote_env_value "${APT_MIRROR}")"
DOCKER_REGISTRY_MIRROR="$(quote_env_value "${DOCKER_REGISTRY_MIRROR}")"
IMAGE_REGISTRY_PREFIX="$(quote_env_value "${IMAGE_REGISTRY_PREFIX}")"
DOCKER_COMPOSE_BINARY_PATH="$(quote_env_value "${DOCKER_COMPOSE_BINARY_PATH}")"
EOF
chmod 0600 "${COMPOSE_ENV}"

log "Rendered runtime configuration."
