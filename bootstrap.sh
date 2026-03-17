#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${REPO_ROOT}/.env"

log() {
  printf '[matrix-hs bootstrap] %s\n' "$*"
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

Mirror resolution order:
  1. --apt-mirror
  2. $APT_MIRROR
  3. APT_MIRROR from .env if present
EOF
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

configure_apt_mirror() {
  local mirror="$1"
  [[ -n "${mirror}" ]] || return 0

  local mirror_root="${mirror%/}"
  local codename="${UBUNTU_CODENAME:-noble}"
  log "Configuring apt mirror: ${mirror_root}"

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

apt_mirror="$(discover_apt_mirror || true)"
configure_apt_mirror "${apt_mirror}"

log "Installing pre-make prerequisites."
export DEBIAN_FRONTEND=noninteractive
${SUDO} apt-get update
${SUDO} apt-get install -y make python3 ca-certificates curl git

log "Bootstrap complete. Next steps:"
printf '%s\n' \
  "  make init-config" \
  "  sudo make install"
