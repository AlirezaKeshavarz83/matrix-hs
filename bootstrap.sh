#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${REPO_ROOT}/.env"
BOOTSTRAP_STATE="${REPO_ROOT}/.bootstrap.env"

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

log_success() {
  printf '%s%s%s\n' "$(colorize_inline '32' '[matrix-hs bootstrap] SUCCESS: ')" "$*" "${COLOR_RESET}"
}

log_info() {
  printf '%s%s%s\n' "$(colorize_inline '36' '[matrix-hs bootstrap] INFO: ')" "$*" "${COLOR_RESET}"
}

log_value() {
  colorize_inline '90' "$*"
}

log_default() {
  colorize_inline '90' "$*"
}

log() {
  printf '%s%s%s\n' "$(colorize_inline '36' '[matrix-hs bootstrap] ')" "$*" "${COLOR_RESET}"
}

warn() {
  printf '%s%s%s\n' "$(colorize_inline '33' '[matrix-hs bootstrap] WARNING: ')" "$*" "${COLOR_RESET}" >&2
}

die() {
  printf '%s%s%s\n' "$(colorize_inline '31' '[matrix-hs bootstrap] ERROR: ')" "$*" "${COLOR_RESET}" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: ./bootstrap.sh

This script prepares a raw Ubuntu 24.04 host to run the Makefile by installing:
  - make
  - python3
  - ca-certificates
  - curl
  - git

Interactive runs follow the guided bootstrap flow from the project docs:
  - DNS resolver
  - apt mirror base URL
  - Docker registry mirror URL
EOF
}

require_resolved() {
  command -v resolvectl >/dev/null 2>&1 || {
    warn "resolvectl is unavailable; skipping DNS action."
    return 1
  }

  systemctl list-unit-files systemd-resolved.service >/dev/null 2>&1 || {
    warn "systemd-resolved is unavailable; skipping DNS action."
    return 1
  }
}

if [[ "$(uname -s)" != "Linux" ]]; then
  die "This bootstrap script supports Linux only."
fi

if ! command -v apt-get >/dev/null 2>&1; then
  die "apt-get is required."
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --help|-h)
      usage
      exit 0
      ;;
    *)
      die "Unknown argument: $1"
      ;;
  esac
  shift
done

if [[ "$(id -u)" -eq 0 ]]; then
  SUDO=""
else
  command -v sudo >/dev/null 2>&1 || die "sudo is required when not running as root."
  SUDO="sudo"
fi

. /etc/os-release
# [[ "${ID}" == "ubuntu" && "${VERSION_ID}" == "24.04" ]] || die "Ubuntu 24.04 is required."

discover_apt_mirror() {
  local machine_mirror=""
  machine_mirror="$(discover_machine_apt_mirror || true)"
  if [[ -n "${machine_mirror}" ]]; then
    printf '%s\n' "${machine_mirror}"
    return
  fi

  if [[ -f /etc/apt/sources.list.d/ubuntu.sources ]]; then
    return 0
  fi

  discover_saved_value "APT_MIRROR"
}

discover_machine_apt_mirror() {
  local sources_file="/etc/apt/sources.list.d/ubuntu.sources"
  [[ -f "${sources_file}" ]] || return 0

  local uri
  local base
  local default_seen=0
  local custom_base=""

  while IFS= read -r uri; do
    uri="${uri%/}"
    base="${uri%/ubuntu}"
    case "${base}" in
      http://archive.ubuntu.com|https://archive.ubuntu.com|http://security.ubuntu.com|https://security.ubuntu.com)
        default_seen=1
        ;;
      *)
        if [[ -z "${custom_base}" ]]; then
          custom_base="${base}"
        elif [[ "${custom_base}" != "${base}" ]]; then
          return 0
        fi
        ;;
    esac
  done < <(awk -F': ' '/^URIs:/ { print $2 }' "${sources_file}")

  if [[ -n "${custom_base}" && "${default_seen}" -eq 0 ]]; then
    printf '%s\n' "${custom_base}"
  fi
}

discover_docker_registry_mirror() {
  discover_saved_value "DOCKER_REGISTRY_MIRROR"
}

discover_saved_value() {
  local key="$1"

  if [[ -n "${!key:-}" ]]; then
    printf '%s\n' "${!key}"
    return
  fi

  local file
  for file in "${ENV_FILE}" "${BOOTSTRAP_STATE}"; do
    [[ -f "${file}" ]] || continue
    awk -F= -v key="${key}" '$1 == key { sub(/^[^=]*=/, "", $0); print $0; exit }' "${file}"
  done | awk 'NF { print; exit }'
}

discover_current_dns_nameserver() {
  if [[ -f /etc/systemd/resolved.conf ]]; then
    awk -F= '
      $1 == "DNS" {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2)
        print $2
        exit
      }
    ' /etc/systemd/resolved.conf
  fi
}

print_intro() {
  [[ -t 0 ]] || return 0

  log_info "Bootstrap setup"
  printf '\n'
}

prompt_dns_nameserver() {
  local current_value="${1-}"

  [[ -t 0 ]] || {
    printf '\n'
    return 0
  }

  printf 'DNS resolver\n' >&2
  if [[ -n "${current_value}" ]]; then
    printf 'Current: %s\n' "$(log_value "${current_value}")${COLOR_RESET}" >&2
  else
    printf 'Current: %s\n' "$(log_value 'unchanged')${COLOR_RESET}" >&2
  fi
  printf 'Enter a resolver IP, press %s to leave it unchanged, or type %s to use the system default:\n' \
    "$(log_default 'Enter ↵')${COLOR_RESET}" \
    "$(log_value 'reset')${COLOR_RESET}" >&2

  local reply
  read -r -p "> " reply
  printf '%s\n' "${reply}"
}

prompt_apt_mirror() {
  local current_value="${1-}"

  [[ -t 0 ]] || {
    printf '\n'
    return 0
  }

  printf 'Apt mirror\n' >&2
  if [[ -n "${current_value}" ]]; then
    printf 'Current: %s\n' "$(log_value "${current_value}")${COLOR_RESET}" >&2
  else
    printf 'Current: %s\n' "$(log_value 'none')${COLOR_RESET}" >&2
  fi
  printf 'Enter an apt mirror base URL, press %s to leave it unchanged, or type %s to restore the Ubuntu defaults:\n' \
    "$(log_default 'Enter ↵')${COLOR_RESET}" \
    "$(log_value 'reset')${COLOR_RESET}" >&2

  local reply
  read -r -p "> " reply
  printf '%s\n' "${reply}"
}

prompt_docker_registry_mirror() {
  local current_value="${1-}"

  [[ -t 0 ]] || {
    printf '\n'
    return 0
  }

  printf 'Docker registry mirror\n' >&2
  if [[ -n "${current_value}" ]]; then
    printf 'Current: %s\n' "$(log_value "${current_value}")${COLOR_RESET}" >&2
  else
    printf 'Current: %s\n' "$(log_value 'none')${COLOR_RESET}" >&2
  fi
  printf 'Enter a Docker registry mirror URL, or press %s to leave it unchanged:\n' \
    "$(log_default 'Enter ↵')${COLOR_RESET}" >&2

  local reply
  read -r -p "> " reply
  printf '%s\n' "${reply}"
}

persist_bootstrap_value() {
  local key="$1"
  local value="$2"
  local file="${BOOTSTRAP_STATE}"
  local tmp
  tmp="$(mktemp)"
  touch "${file}"
  awk -F= -v key="${key}" -v value="${value}" '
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
  chmod 0644 "${file}"
}

set_dns_nameserver() {
  local nameserver="$1"
  require_resolved || return 0

  log "Configuring systemd-resolved nameserver: $(log_value "${nameserver}")"

  if [[ -f /etc/systemd/resolved.conf ]]; then
    ${SUDO} cp -n /etc/systemd/resolved.conf /etc/systemd/resolved.conf.bootstrap.bak 2>/dev/null || true
  fi

  cat <<EOF | ${SUDO} tee /etc/systemd/resolved.conf >/dev/null
[Resolve]
DNS=${nameserver}
EOF

  ${SUDO} systemctl restart systemd-resolved
  log_success "DNS resolver configured."
}

reset_dns_nameserver() {
  require_resolved || return 0

  if [[ -f /etc/systemd/resolved.conf ]]; then
    ${SUDO} cp -n /etc/systemd/resolved.conf /etc/systemd/resolved.conf.bootstrap.bak 2>/dev/null || true
  fi

  cat <<'EOF' | ${SUDO} tee /etc/systemd/resolved.conf >/dev/null
[Resolve]
EOF

  ${SUDO} systemctl restart systemd-resolved
  log_success "DNS resolver reset to system default."
}

verify_dns_resolution() {
  require_resolved || return 0

  if resolvectl query google.com >/dev/null 2>&1; then
    log_success "DNS resolution check succeeded for $(log_value 'google.com')."
  else
    warn "DNS resolution check failed for google.com."
  fi
}

write_apt_mirror_sources() {
  local mirror="$1"
  local sources_file="/etc/apt/sources.list.d/ubuntu.sources"
  local backup_file="${sources_file}.matrix-hs.bak"
  local codename="${UBUNTU_CODENAME:-noble}"

  ${SUDO} rm -f /etc/apt/sources.list.d/matrix-hs-mirror.list /etc/apt/sources.list.d/matrix-hs-bootstrap-mirror.list

  if [[ -f "${sources_file}" && ! -f "${backup_file}" ]]; then
    ${SUDO} cp -n "${sources_file}" "${backup_file}" 2>/dev/null || true
  fi

  if [[ -f "${backup_file}" ]]; then
    ${SUDO} cp "${backup_file}" "${sources_file}"
  else
    cat <<EOF | ${SUDO} tee "${sources_file}" >/dev/null
Types: deb
URIs: http://archive.ubuntu.com/ubuntu
Suites: ${codename} ${codename}-updates ${codename}-backports
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg

Types: deb
URIs: http://security.ubuntu.com/ubuntu
Suites: ${codename}-security
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
EOF
  fi

  [[ -n "${mirror}" ]] || return 0

  local mirror_root="${mirror%/}"
  ${SUDO} sed -i \
    -e "s|^URIs: .*$|URIs: ${mirror_root}/ubuntu|g" \
    "${sources_file}"
}

print_install_summary() {
  local dns_status="$1"
  local apt_status="$2"
  local docker_status="$3"

  printf 'Install summary\n'
  printf '%s\n' \
    "- DNS resolver: ${dns_status}" \
    "- Apt mirror: ${apt_status}" \
    "- Docker registry mirror: ${docker_status}" \
    "- Packages: make, python3, ca-certificates, curl, git"
}

confirm_continue() {
  [[ -t 0 ]] || return 0

  local reply
  printf '\nContinue? [Y/n]\n'
  read -r -p "> " reply
  case "${reply}" in
    ""|y|Y|yes|YES|Yes) ;;
    *) die "Bootstrap cancelled." ;;
  esac
}

current_dns_nameserver="$(discover_current_dns_nameserver || true)"
current_apt_mirror="$(discover_apt_mirror || true)"
current_docker_registry_mirror="$(discover_docker_registry_mirror || true)"

print_intro
dns_nameserver_input="$(prompt_dns_nameserver "${current_dns_nameserver}" || true)"
printf '\n'
apt_mirror_input="$(prompt_apt_mirror "${current_apt_mirror}" || true)"
printf '\n'
docker_registry_mirror_input="$(prompt_docker_registry_mirror "${current_docker_registry_mirror}" || true)"
printf '\n'

dns_summary=""
apt_summary=""
docker_summary=""
apt_mirror_active=""
docker_registry_mirror_active=""

case "${dns_nameserver_input}" in
  "")
    log "DNS resolver unchanged."
    if [[ -n "${current_dns_nameserver}" ]]; then
      dns_summary="${current_dns_nameserver}"
    else
      dns_summary="unchanged"
    fi
    ;;
  reset)
    reset_dns_nameserver
    dns_summary="system default"
    ;;
  *)
    set_dns_nameserver "${dns_nameserver_input}"
    dns_summary="${dns_nameserver_input}"
    ;;
esac

verify_dns_resolution
printf '\n'

if [[ "${apt_mirror_input}" == "reset" ]]; then
  write_apt_mirror_sources ""
  log_success "Apt mirror reset to Ubuntu defaults."
elif [[ -n "${apt_mirror_input}" ]]; then
  apt_mirror_active="${apt_mirror_input}"
  log_success "Apt mirror selected: $(log_value "${apt_mirror_active}")"
elif [[ -n "${current_apt_mirror}" ]]; then
  apt_mirror_active="${current_apt_mirror}"
  log "Apt mirror unchanged."
else
  log "Apt mirror unchanged."
fi

if [[ -n "${apt_mirror_active}" ]]; then
  apt_summary="${apt_mirror_active}"
elif [[ "${apt_mirror_input}" == "reset" ]]; then
  apt_summary="system default"
else
  apt_summary="skipped"
fi

if [[ -n "${docker_registry_mirror_input}" ]]; then
  docker_registry_mirror_active="${docker_registry_mirror_input}"
  log_success "Docker registry mirror selected: $(log_value "${docker_registry_mirror_active}")"
elif [[ -n "${current_docker_registry_mirror}" ]]; then
  docker_registry_mirror_active="${current_docker_registry_mirror}"
  log "Docker registry mirror unchanged."
else
  log "Docker registry mirror unchanged."
fi

if [[ -n "${docker_registry_mirror_active}" ]]; then
  docker_summary="${docker_registry_mirror_active}"
else
  docker_summary="skipped"
fi

persist_bootstrap_value "APT_MIRROR" "${apt_mirror_active}"
persist_bootstrap_value "DOCKER_REGISTRY_MIRROR" "${docker_registry_mirror_active}"

printf '\n'
print_install_summary "${dns_summary}" "${apt_summary}" "${docker_summary}"
confirm_continue
printf '\n'

export DEBIAN_FRONTEND=noninteractive
if [[ -n "${apt_mirror_active}" ]]; then
  log_info "Step 1/3: writing apt mirror sources"
  write_apt_mirror_sources "${apt_mirror_active}"
  log_info "Step 2/3: updating apt package lists"
  ${SUDO} apt-get update
  log_info "Step 3/3: installing bootstrap packages"
else
  log_info "Step 1/2: updating apt package lists"
  ${SUDO} apt-get update
  log_info "Step 2/2: installing bootstrap packages"
fi

${SUDO} apt-get install -y make python3 ca-certificates curl git

printf '\n'
log_success "Bootstrap complete."
log "Next steps:"
printf '%s\n' \
  "  $(log_value 'make init-config')" \
  "  $(log_value 'sudo make install')"
