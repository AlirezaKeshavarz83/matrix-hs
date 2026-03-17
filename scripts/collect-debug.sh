#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root

output="${1:-/tmp/matrix-hs-debug-$(date +%Y%m%d%H%M%S).tar.gz}"
tmpdir="$(mktemp -d)"

compose_cmd ps > "${tmpdir}/compose-ps.txt" || true
compose_cmd logs --tail=200 > "${tmpdir}/compose-logs.txt" || true
if [[ -n "${REPO_ROOT}" && -f "${REPO_ROOT}/.env" ]]; then
  cp -a "${REPO_ROOT}/.env" "${tmpdir}/repo-env.txt" || true
fi
cp -a "${COMPOSE_ENV}" "${tmpdir}/runtime.env" || true
tar -C "${tmpdir}" -czf "${output}" .
rm -rf "${tmpdir}"

printf '%s\n' "${output}"
