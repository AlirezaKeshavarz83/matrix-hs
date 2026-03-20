#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

usage() {
  cat <<EOF
Usage: $(basename "$0") [--cert /path/to/fullchain.pem --key /path/to/privkey.pem]

Installs certificate files into:
  ${TLS_SOURCE_CERT}
  ${TLS_SOURCE_KEY}

If no arguments are given, validates and normalizes the files already present there.
EOF
}

cert_path=""
key_path=""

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
    --help|-h)
      usage
      exit 0
      ;;
    *)
      die "Unknown argument: $1"
      ;;
  esac
done

if [[ -n "${cert_path}" && -z "${key_path}" ]] || [[ -z "${cert_path}" && -n "${key_path}" ]]; then
  die "--cert and --key must be provided together."
fi

ensure_root
require_cmd openssl

if [[ -z "${cert_path}" ]]; then
  cert_path="${TLS_SOURCE_CERT}"
  key_path="${TLS_SOURCE_KEY}"
else
  require_cmd install
fi

[[ -f "${cert_path}" ]] || die "Certificate file not found: $(log_value "${cert_path}")"
[[ -f "${key_path}" ]] || die "Private key file not found: $(log_value "${key_path}")"

cert_pubkey="$(openssl x509 -in "${cert_path}" -pubkey -noout | openssl pkey -pubin -outform PEM 2>/dev/null)" || die "Unable to read public key from certificate."
key_pubkey="$(openssl pkey -in "${key_path}" -pubout -outform PEM 2>/dev/null)" || die "Unable to read private key. Check format and permissions."
[[ "${cert_pubkey}" == "${key_pubkey}" ]] || die "TLS cert and key do not match."

mkdir -p "${TLS_SOURCE_DIR}"
chmod 0755 "${TLS_SOURCE_DIR}"

if [[ "${cert_path}" != "${TLS_SOURCE_CERT}" || "${key_path}" != "${TLS_SOURCE_KEY}" ]]; then
  tmp_dir="$(mktemp -d)"
  trap 'rm -rf "${tmp_dir}"' EXIT

  install -m 0644 "${cert_path}" "${tmp_dir}/fullchain.pem"
  install -m 0600 "${key_path}" "${tmp_dir}/privkey.pem"
  install -o root -g root -m 0644 "${tmp_dir}/fullchain.pem" "${TLS_SOURCE_CERT}"
  install -o root -g root -m 0600 "${tmp_dir}/privkey.pem" "${TLS_SOURCE_KEY}"
else
  chown root:root "${TLS_SOURCE_CERT}" "${TLS_SOURCE_KEY}"
  chmod 0644 "${TLS_SOURCE_CERT}"
  chmod 0600 "${TLS_SOURCE_KEY}"
fi

log_success "Installed certificates into $(log_value "${TLS_SOURCE_DIR}")"
