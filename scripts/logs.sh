#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

ensure_root

if [[ -n "${SERVICE:-}" ]]; then
  compose_cmd logs -f --tail=200 "${SERVICE}"
else
  compose_cmd logs -f --tail=200
fi
