#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "$0")" && pwd)/lib.sh"

load_env
require_cmd jq

admin_auth_curl GET "/_synapse/admin/v1/registration_tokens" | jq
