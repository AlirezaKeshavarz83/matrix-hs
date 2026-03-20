#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--cert /path/to/fullchain.pem --key /path/to/privkey.pem] --target user@host

Copies local certificate files into /etc/matrix/certs on a remote host.
Run make install-certs on the host afterwards to validate and normalize them.

If --cert and --key are omitted, the script reuses the last successful
make gen-certs result saved in:
  ${GEN_CERTS_STATE}

If the local source files are not readable by the current user, the script will
try to stage them through sudo before sending them.
EOF
}

cert_path=""
key_path=""
target=""

read_state_value() {
  local key="$1"

  [[ -f "${GEN_CERTS_STATE}" ]] || return 1

  if [[ -r "${GEN_CERTS_STATE}" ]]; then
    get_env_value "${GEN_CERTS_STATE}" "${key}"
    return 0
  fi

  if command -v sudo >/dev/null 2>&1; then
    sudo awk -F= -v key="${key}" '$1 == key { sub(/^[^=]*=/, "", $0); print $0; exit }' "${GEN_CERTS_STATE}" 2>/dev/null
    return 0
  fi

  return 1
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --cert)
      cert_path="${2:-}"
      shift 2
      ;;
    --key)
      key_path="${2:-}"
      shift 2
      ;;
    --target)
      target="${2:-}"
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      printf '[matrix-hs] ERROR: Unknown argument: %s\n' "$1" >&2
      exit 1
      ;;
  esac
done

if [[ -n "${cert_path}" && -z "${key_path}" ]] || [[ -z "${cert_path}" && -n "${key_path}" ]]; then
  die "--cert and --key must be provided together."
fi
[[ -n "${target}" ]] || {
  printf '[matrix-hs] ERROR: --target is required.\n' >&2
  exit 1
}

if [[ -z "${cert_path}" ]]; then
  [[ -f "${GEN_CERTS_STATE}" ]] || die "No saved gen-certs state found at ${GEN_CERTS_STATE}. Pass --cert and --key or run make gen-certs first."
  apex_domain="$(read_state_value "GEN_CERTS_APEX_DOMAIN")"
  live_dir="$(read_state_value "LETSENCRYPT_LIVE_DIR")"
  [[ -n "${apex_domain}" ]] || die "Saved gen-certs state is missing GEN_CERTS_APEX_DOMAIN."
  [[ -n "${live_dir}" ]] || live_dir="/etc/letsencrypt/live/${apex_domain}"
  cert_path="${live_dir}/fullchain.pem"
  key_path="${live_dir}/privkey.pem"
fi

stage_dir="$(mktemp -d)"
remote_tmp=""
cleanup() {
  rm -rf "${stage_dir}"
  if [[ -n "${remote_tmp}" ]]; then
    ssh "${target}" "rm -rf '${remote_tmp}'" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

stage_local_file() {
  local source_path="$1"
  local dest_path="$2"
  local mode="$3"

  if cp -L "${source_path}" "${dest_path}" 2>/dev/null; then
    chmod "${mode}" "${dest_path}"
    return 0
  fi

  command -v sudo >/dev/null 2>&1 || {
    printf '[matrix-hs] ERROR: Cannot read %s and sudo is unavailable.\n' "${source_path}" >&2
    exit 1
  }

  sudo cp -L "${source_path}" "${dest_path}" 2>/dev/null || {
    printf '[matrix-hs] ERROR: Failed to copy %s. Check the path and permissions.\n' "${source_path}" >&2
    exit 1
  }
  sudo chown "$(id -un)":"$(id -gn)" "${dest_path}"
  chmod "${mode}" "${dest_path}"
}

stage_local_file "${cert_path}" "${stage_dir}/fullchain.pem" 0644
stage_local_file "${key_path}" "${stage_dir}/privkey.pem" 0600

remote_tmp="$(ssh "${target}" 'mktemp -d /tmp/matrix-certs.XXXXXX')"
scp "${stage_dir}/fullchain.pem" "${target}:${remote_tmp}/fullchain.pem"
scp "${stage_dir}/privkey.pem" "${target}:${remote_tmp}/privkey.pem"
ssh "${target}" "sudo mkdir -p /etc/matrix/certs && sudo cp '${remote_tmp}/fullchain.pem' /etc/matrix/certs/fullchain.pem && sudo cp '${remote_tmp}/privkey.pem' /etc/matrix/certs/privkey.pem"

printf '[matrix-hs] Sent certificates to %s:/etc/matrix/certs\n' "${target}"
printf '[matrix-hs] Next on the remote host: sudo make install-certs\n'
