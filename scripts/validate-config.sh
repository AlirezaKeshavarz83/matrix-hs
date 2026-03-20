#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd jq
require_cmd docker
export_effective_images

[[ -f "${CONFIG_DIR}/synapse/homeserver.yaml" ]] || die "Generated Synapse config is missing: $(log_value "${CONFIG_DIR}/synapse/homeserver.yaml")"
grep -q '^server_name:' "${CONFIG_DIR}/synapse/homeserver.yaml" || die "Synapse config missing server_name."
grep -q '^registration_requires_token: true' "${CONFIG_DIR}/synapse/homeserver.yaml" || die "Synapse token registration not enabled."
grep -q '^turn_shared_secret:' "${CONFIG_DIR}/synapse/homeserver.yaml" || die "Synapse TURN secret missing."
grep -q '^use-auth-secret' "${CONFIG_DIR}/coturn/turnserver.conf" || die "Coturn shared-secret mode missing."

jq empty "${CONFIG_DIR}/well-known/client" >/dev/null
jq empty "${CONFIG_DIR}/well-known/server" >/dev/null
jq empty "${CONFIG_DIR}/element-web/config.json" >/dev/null
jq empty "${CONFIG_DIR}/synapse-admin/config.json" >/dev/null

tmp_matrix_conf="$(mktemp)"
trap 'rm -f "${tmp_matrix_conf}"' EXIT
sed \
  -e "s/server synapse:${SYNAPSE_HTTP_PORT};/server 127.0.0.1:${SYNAPSE_HTTP_PORT};/" \
  -e 's/server element-web:80;/server 127.0.0.1:8080;/' \
  -e 's/server synapse-admin:80;/server 127.0.0.1:8081;/' \
  "${CONFIG_DIR}/nginx/matrix.conf" > "${tmp_matrix_conf}"

docker run --rm \
  -v "${CONFIG_DIR}/nginx/nginx.conf:/etc/nginx/nginx.conf:ro" \
  -v "${tmp_matrix_conf}:/etc/nginx/conf.d/default.conf:ro" \
  -v "${CERTS_DIR}:/etc/nginx/certs:ro" \
  -v "${AUTH_DIR}:/etc/nginx/auth:ro" \
  "${NGINX_IMAGE_EFFECTIVE}" nginx -t >/dev/null

log_success "Generated configuration validated."
