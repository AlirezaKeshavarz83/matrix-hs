#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root

mkdir -p \
  "${CONFIG_DIR}/synapse" \
  "${CONFIG_DIR}/nginx" \
  "${CONFIG_DIR}/coturn" \
  "${CONFIG_DIR}/element-web" \
  "${CONFIG_DIR}/synapse-admin" \
  "${CONFIG_DIR}/well-known" \
  "${DATA_DIR}/synapse" \
  "${DATA_DIR}/postgres" \
  "${DATA_DIR}/coturn" \
  "${CERTS_DIR}" \
  "${AUTH_DIR}" \
  "${BIN_DIR}" \
  "${LOGS_DIR}/nginx"

chmod 0755 "${MATRIX_ROOT}" "${CONFIG_DIR}" "${DATA_DIR}" "${CERTS_DIR}" "${AUTH_DIR}" "${BIN_DIR}" "${LOGS_DIR}"
chmod 0777 "${DATA_DIR}/synapse" "${DATA_DIR}/coturn"
chmod 0770 "${LOGS_DIR}/nginx"
chmod 0700 "${DATA_DIR}/postgres"
chown 999:999 "${DATA_DIR}/postgres"

install -m 0644 "${REPO_ROOT}/compose/docker-compose.yml" "${COMPOSE_FILE}"
install -m 0644 "${REPO_ROOT}/systemd/matrix-stack.service" /etc/systemd/system/matrix-stack.service
install -m 0644 "${REPO_ROOT}/config/synapse/log.config" "${CONFIG_DIR}/synapse/log.config"

for script in lib.sh doctor.sh create-admin.sh create-user.sh create-registration-token.sh list-registration-tokens.sh revoke-registration-token.sh install-certs.sh; do
  install -m 0755 "${REPO_ROOT}/scripts/${script}" "${BIN_DIR}/${script}"
done
ln -sf "${BIN_DIR}/doctor.sh" "${BIN_DIR}/doctor"
ln -sf "${BIN_DIR}/create-admin.sh" "${BIN_DIR}/create-admin"
ln -sf "${BIN_DIR}/create-user.sh" "${BIN_DIR}/create-user"
ln -sf "${BIN_DIR}/create-registration-token.sh" "${BIN_DIR}/create-registration-token"
ln -sf "${BIN_DIR}/list-registration-tokens.sh" "${BIN_DIR}/list-registration-tokens"
ln -sf "${BIN_DIR}/revoke-registration-token.sh" "${BIN_DIR}/revoke-registration-token"
ln -sf "${BIN_DIR}/install-certs.sh" "${BIN_DIR}/install-certs"

if command -v systemctl >/dev/null 2>&1; then
  systemctl daemon-reload
  systemctl enable matrix-stack.service >/dev/null 2>&1 || true
fi

log_success "Ensured layout under $(log_value "${MATRIX_ROOT}")"
