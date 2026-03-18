#!/usr/bin/env python3
from __future__ import annotations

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


def prompt_yes_no(label: str, default: bool = True) -> bool:
    suffix = "[Y/n]" if default else "[y/N]"
    while True:
        value = input(f"{label} {suffix}: ").strip().lower()
        if not value:
            return default
        if value in {"y", "yes"}:
            return True
        if value in {"n", "no"}:
            return False


def render_env(
    server_name: str,
    public_ip: str,
    cert_path: str,
    key_path: str,
    apt_mirror: str,
    docker_registry_mirror: str,
    image_registry_prefix: str,
) -> str:
    restricted_network_mode = "true" if any(
        [apt_mirror, docker_registry_mirror, image_registry_prefix]
    ) else "false"
    return "\n".join(
        [
            f"SERVER_NAME={server_name}",
            f"TURN_PUBLIC_IP={public_ip}",
            f"TLS_CERT_PATH={cert_path}",
            f"TLS_KEY_PATH={key_path}",
            "",
            "# Mirror settings",
            f"RESTRICTED_NETWORK_MODE={restricted_network_mode}",
            f"APT_MIRROR={apt_mirror}",
            f"DOCKER_REGISTRY_MIRROR={docker_registry_mirror}",
            f"IMAGE_REGISTRY_PREFIX={image_registry_prefix}",
            "",
        ]
    )


def main() -> int:
    if ENV_PATH.exists():
        print(f"{ENV_PATH} already exists.")
        print("Remove it and run `make init-config` again.")
        return 1

    server_name = prompt("Matrix domain", "matrix.example.com")
    public_ip = prompt("Public IP", "203.0.113.10")
    cert_path = prompt("TLS cert path", "/root/fullchain.pem")
    key_path = prompt("TLS key path", "/root/privkey.pem")

    apt_mirror = ""
    docker_registry_mirror = ""
    image_registry_prefix = ""

    if prompt_yes_no("Set mirror values now?", default=True):
        apt_mirror = prompt("APT mirror", "")
        docker_registry_mirror = prompt("Docker registry mirror", "")
        image_registry_prefix = prompt("Image registry prefix", "")

    ENV_PATH.write_text(
        render_env(
            server_name,
            public_ip,
            cert_path,
            key_path,
            apt_mirror,
            docker_registry_mirror,
            image_registry_prefix,
        ),
        encoding="ascii",
    )
    print(f"Wrote {ENV_PATH}")
    print("Next: run `sudo make install`.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
