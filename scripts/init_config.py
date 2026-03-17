#!/usr/bin/env python3
from __future__ import annotations

import argparse
from pathlib import Path


REPO_ROOT = Path(__file__).resolve().parent.parent
ENV_PATH = REPO_ROOT / ".env"


def prompt(label: str, default: str | None = None) -> str:
    suffix = f" [{default}]" if default else ""
    while True:
        value = input(f"{label}{suffix}: ").strip()
        if value:
            return value
        if default is not None:
            return default


def render_env(server_name: str, public_ip: str, cert_path: str, key_path: str) -> str:
    return "\n".join(
        [
            f"SERVER_NAME={server_name}",
            f"TURN_PUBLIC_IP={public_ip}",
            f"TLS_CERT_PATH={cert_path}",
            f"TLS_KEY_PATH={key_path}",
            "",
            "# Optional restricted-network settings",
            "RESTRICTED_NETWORK_MODE=false",
            "APT_MIRROR=",
            "DOCKER_REGISTRY_MIRROR=",
            "IMAGE_REGISTRY_PREFIX=",
            "DOCKER_COMPOSE_BINARY_PATH=",
            "",
        ]
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Create a minimal .env for matrix-hs.")
    parser.add_argument("--server-name")
    parser.add_argument("--public-ip")
    parser.add_argument("--tls-cert-path")
    parser.add_argument("--tls-key-path")
    parser.add_argument("--force", action="store_true", help="overwrite .env if it exists")
    args = parser.parse_args()

    if ENV_PATH.exists() and not args.force:
        print(f"{ENV_PATH} already exists. Use --force to overwrite it.")
        return 1

    server_name = args.server_name or prompt("Matrix domain", "matrix.example.com")
    public_ip = args.public_ip or prompt("Public IP", "203.0.113.10")
    cert_path = args.tls_cert_path or prompt("TLS cert path", "/root/fullchain.pem")
    key_path = args.tls_key_path or prompt("TLS key path", "/root/privkey.pem")

    ENV_PATH.write_text(render_env(server_name, public_ip, cert_path, key_path), encoding="ascii")
    print(f"Wrote {ENV_PATH}")
    print("Next: review restricted-network settings if needed, then run `sudo make install`.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
