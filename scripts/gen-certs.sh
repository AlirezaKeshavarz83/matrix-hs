#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

usage() {
  cat <<EOF
Usage: $(basename "$0")

Prompts for a domain or hostname, normalizes it to an apex domain, and issues
one certificate covering:
  <apex>
  *.<apex>

The script uses Certbot manual DNS challenge and saves non-secret local metadata in:
  ${GEN_CERTS_STATE}

After a successful run, you can use:
  make send-certs TARGET=user@host
EOF
}

guess_apex_domain() {
  local input_domain="$1"
  IFS='.' read -r -a labels <<< "${input_domain}"
  if (( ${#labels[@]} <= 2 )); then
    printf '%s\n' "${input_domain}"
    return
  fi
  printf '%s.%s\n' "${labels[${#labels[@]}-2]}" "${labels[${#labels[@]}-1]}"
}

resolve_live_dir() {
  local apex_domain="$1"
  local candidate

  for candidate in \
    "/etc/letsencrypt/live/${apex_domain}" \
    "/etc/letsencrypt/live/${apex_domain}-0001" \
    "/etc/letsencrypt/live/${apex_domain}-0002"; do
    if [[ -d "${candidate}" ]]; then
      printf '%s\n' "${candidate}"
      return
    fi
  done

  candidate="$(find /etc/letsencrypt/live -mindepth 1 -maxdepth 1 -type d -name "${apex_domain}*" 2>/dev/null | sort | tail -n 1)"
  [[ -n "${candidate}" ]] && printf '%s\n' "${candidate}"
}

can_stage_path() {
  local source_path="$1"
  local dest_path="$2"

  if cp -L "${source_path}" "${dest_path}" 2>/dev/null; then
    rm -f "${dest_path}"
    return 0
  fi

  if command -v sudo >/dev/null 2>&1 && sudo cp -L "${source_path}" "${dest_path}" 2>/dev/null; then
    rm -f "${dest_path}"
    return 0
  fi

  rm -f "${dest_path}"
  return 1
}

if [[ "${1:-}" =~ ^(-h|--help)$ ]]; then
  usage
  exit 0
fi

[[ $# -eq 0 ]] || die "Unknown argument: $1"

require_cmd certbot

input_domain="$(prompt_value "Matrix domain or hostname" "")"
[[ -n "${input_domain}" ]] || die "A domain or hostname is required."

normalized_input="$(printf '%s' "${input_domain}" | tr '[:upper:]' '[:lower:]')"
normalized_input="${normalized_input%.}"
[[ "${normalized_input}" == *.* ]] || die "Enter a valid domain name."

apex_guess="$(guess_apex_domain "${normalized_input}")"
apex_domain="$(prompt_value "Apex domain for certificate issuance" "${apex_guess}")"
apex_domain="$(printf '%s' "${apex_domain}" | tr '[:upper:]' '[:lower:]')"
apex_domain="${apex_domain%.}"
[[ "${apex_domain}" == *.* ]] || die "Apex domain must be a valid domain name."

log_info "Issuing certificate for $(log_value "${apex_domain}") and $(log_value "*.${apex_domain}")"
certbot certonly \
  --manual \
  --preferred-challenges dns \
  --cert-name "${apex_domain}" \
  -d "${apex_domain}" \
  -d "*.${apex_domain}"

live_dir="$(resolve_live_dir "${apex_domain}")"
[[ -n "${live_dir}" ]] || die "Certbot completed, but no Let's Encrypt live directory was found for $(log_value "${apex_domain}")."

fullchain_path="${live_dir}/fullchain.pem"
privkey_path="${live_dir}/privkey.pem"
[[ -f "${fullchain_path}" ]] || die "Certificate file not found after issuance: $(log_value "${fullchain_path}")"
[[ -f "${privkey_path}" ]] || die "Private key file not found after issuance: $(log_value "${privkey_path}")"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "${tmp_dir}"' EXIT
can_stage_path "${fullchain_path}" "${tmp_dir}/fullchain.pem" || die "Issued certificate is not readable. Check $(log_value "${fullchain_path}") permissions."
can_stage_path "${privkey_path}" "${tmp_dir}/privkey.pem" || die "Issued private key is not readable. Check $(log_value "${privkey_path}") permissions."

persist_local_state_value "${GEN_CERTS_STATE}" "GEN_CERTS_APEX_DOMAIN" "${apex_domain}"
persist_local_state_value "${GEN_CERTS_STATE}" "LETSENCRYPT_LIVE_DIR" "${live_dir}"

log_success "Saved certificate metadata to $(log_value "${GEN_CERTS_STATE}")"
log_info "Next: $(log_value 'make send-certs TARGET=user@host')"
