#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${REPO_ROOT}/.env"

log() {
  printf '[matrix-hs bootstrap] %s\n' "$*"
}

warn() {
  printf '[matrix-hs bootstrap] WARNING: %s\n' "$*" >&2
}

die() {
  printf '[matrix-hs bootstrap] ERROR: %s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
Usage: ./bootstrap.sh [--apt-mirror URL]

This script prepares a raw Ubuntu 24.04 host to run the Makefile by installing:
  - make
  - python3
  - ca-certificates
  - curl
  - git

Interactive runs follow the guided bootstrap flow from the project docs:
  - DNS resolver
  - apt mirror base URL

Apt mirror resolution order:
  1. --apt-mirror
  2. $APT_MIRROR
  3. APT_MIRROR from .env if present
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

APT_MIRROR_ARG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --apt-mirror)
      shift
      [[ $# -gt 0 ]] || die "Missing value for --apt-mirror"
      APT_MIRROR_ARG="$1"
      ;;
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
[[ "${ID}" == "ubuntu" && "${VERSION_ID}" == "24.04" ]] || die "Ubuntu 24.04 is required."

discover_apt_mirror() {
  if [[ -n "${APT_MIRROR_ARG}" ]]; then
    printf '%s\n' "${APT_MIRROR_ARG}"
    return
  fi

  if [[ -n "${APT_MIRROR:-}" ]]; then
    printf '%s\n' "${APT_MIRROR}"
    return
  fi

  if [[ -f "${ENV_FILE}" ]]; then
    awk -F= '$1 == "APT_MIRROR" { sub(/^[^=]*=/, "", $0); print $0; exit }' "${ENV_FILE}"
  fi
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

  log "Bootstrap setup"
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
    printf 'Current: %s\n' "${current_value}" >&2
  else
    printf 'Current: unchanged\n' >&2
  fi
  printf '%s\n' "Enter a resolver IP, press Enter to leave it unchanged, or type reset to use the system default:" >&2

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
    printf 'Current: %s\n' "${current_value}" >&2
  else
    printf 'Current: none\n' >&2
  fi
  printf '%s\n' "Enter an apt mirror base URL, or press Enter to leave it unchanged:" >&2

  local reply
  read -r -p "> " reply
  printf '%s\n' "${reply}"
}

set_dns_nameserver() {
  local nameserver="$1"
  require_resolved || return 0

  log "Configuring systemd-resolved nameserver: ${nameserver}"

  if [[ -f /etc/systemd/resolved.conf ]]; then
    ${SUDO} cp -n /etc/systemd/resolved.conf /etc/systemd/resolved.conf.bootstrap.bak 2>/dev/null || true
  fi

  cat <<EOF | ${SUDO} tee /etc/systemd/resolved.conf >/dev/null
[Resolve]
DNS=${nameserver}
EOF

  ${SUDO} systemctl restart systemd-resolved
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
  log "DNS resolver reset to system default."
}

verify_dns_resolution() {
  require_resolved || return 0

  if resolvectl query google.com >/dev/null 2>&1; then
    log "DNS resolution check succeeded for google.com."
  else
    warn "DNS resolution check failed for google.com."
  fi
}

write_apt_mirror_sources() {
  local mirror="$1"
  local mirror_root="${mirror%/}"
  local codename="${UBUNTU_CODENAME:-noble}"

  cat <<EOF | ${SUDO} tee /etc/apt/sources.list.d/matrix-hs-bootstrap-mirror.list >/dev/null
# matrix-hs bootstrap mirror sources
deb ${mirror_root}/ubuntu ${codename} main restricted universe multiverse
deb ${mirror_root}/ubuntu ${codename}-updates main restricted universe multiverse
deb ${mirror_root}/ubuntu ${codename}-security main restricted universe multiverse
deb ${mirror_root}/ubuntu ${codename}-backports main restricted universe multiverse
EOF

  if [[ -f /etc/apt/sources.list.d/ubuntu.sources ]]; then
    ${SUDO} cp -n /etc/apt/sources.list.d/ubuntu.sources /etc/apt/sources.list.d/ubuntu.sources.bootstrap.bak 2>/dev/null || true
    ${SUDO} sed -i "s|http://archive.ubuntu.com/ubuntu|${mirror_root}/ubuntu|g" /etc/apt/sources.list.d/ubuntu.sources
    ${SUDO} sed -i "s|http://security.ubuntu.com/ubuntu|${mirror_root}/ubuntu|g" /etc/apt/sources.list.d/ubuntu.sources
  fi

  local list
  for list in /etc/apt/sources.list /etc/apt/sources.list.d/*.list; do
    [[ -f "${list}" ]] || continue
    ${SUDO} cp -n "${list}" "${list}.bootstrap.bak" 2>/dev/null || true
    ${SUDO} sed -i "s|http://archive.ubuntu.com/ubuntu|${mirror_root}/ubuntu|g" "${list}"
    ${SUDO} sed -i "s|http://security.ubuntu.com/ubuntu|${mirror_root}/ubuntu|g" "${list}"
  done
}

print_install_summary() {
  local dns_status="$1"
  local apt_status="$2"

  printf 'Install summary\n'
  printf '%s\n' \
    "- DNS resolver: ${dns_status}" \
    "- Apt mirror: ${apt_status}" \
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

print_intro
dns_nameserver_input="$(prompt_dns_nameserver "${current_dns_nameserver}" || true)"
printf '\n'
apt_mirror_input="$(prompt_apt_mirror "${current_apt_mirror}" || true)"
printf '\n'

dns_summary=""
apt_summary=""
apt_mirror_active=""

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

if [[ -n "${apt_mirror_input}" ]]; then
  apt_mirror_active="${apt_mirror_input}"
  log "Apt mirror selected: ${apt_mirror_active}"
elif [[ -n "${current_apt_mirror}" ]]; then
  apt_mirror_active="${current_apt_mirror}"
  log "Apt mirror unchanged."
else
  log "Apt mirror unchanged."
fi

if [[ -n "${apt_mirror_active}" ]]; then
  apt_summary="${apt_mirror_active}"
else
  apt_summary="skipped"
fi

printf '\n'
print_install_summary "${dns_summary}" "${apt_summary}"
confirm_continue
printf '\n'

export DEBIAN_FRONTEND=noninteractive
if [[ -n "${apt_mirror_active}" ]]; then
  log "Step 1/3: writing apt mirror sources"
  write_apt_mirror_sources "${apt_mirror_active}"
  log "Step 2/3: updating apt package lists"
  ${SUDO} apt-get update
  log "Step 3/3: installing bootstrap packages"
else
  log "Step 1/2: updating apt package lists"
  ${SUDO} apt-get update
  log "Step 2/2: installing bootstrap packages"
fi

${SUDO} apt-get install -y make python3 ca-certificates curl git

printf '\n'
log "Bootstrap complete."
log "Next steps:"
printf '%s\n' \
  "  make init-config" \
  "  sudo make install"
