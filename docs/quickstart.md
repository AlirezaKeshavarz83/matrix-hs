# Quickstart

This is the shortest practical path. It assumes:

- Ubuntu 24.04
- a VPS with SSH and `sudo`
- a domain already pointing at the VPS
- certificate and key files already present on the VPS

## 1. Clone The Repo

```bash
git clone <repo-url> matrix-hs
cd matrix-hs
sudo ./bootstrap.sh
make init-config
```

If the host needs an apt mirror before it can even install `make`, run:

```bash
sudo ./bootstrap.sh --apt-mirror http://mirror-linux.runflare.com
```

`bootstrap.sh` installs the pre-`make` prerequisites only:

- `make`
- `python3`
- `ca-certificates`
- `curl`
- `git`

## 2. Edit `.env`

Set at minimum:

```env
SERVER_NAME=matrix.example.com
TURN_PUBLIC_IP=203.0.113.10
TLS_CERT_PATH=/root/fullchain.pem
TLS_KEY_PATH=/root/privkey.pem
```

If the server is on a restricted network, also set:

```env
RESTRICTED_NETWORK_MODE=true
APT_MIRROR=http://mirror-linux.runflare.com
DOCKER_REGISTRY_MIRROR=https://mirror-docker.runflare.com/
DOCKER_COMPOSE_BINARY_PATH=/root/docker-compose-linux-x86_64
```

## 3. Install Host Prerequisites

```bash
sudo make install
```

What this does:

- creates `/opt/matrix`
- installs host packages
- installs Docker from Ubuntu packages
- configures optional apt and Docker mirrors
- installs the local Compose plugin if `DOCKER_COMPOSE_BINARY_PATH` is set
- keeps generated passwords and secrets out of `.env`
- enables the systemd unit
- runs preflight checks

## 4. Start The Stack

```bash
sudo make up
```

This runs configure, renders config files, validates them, starts containers, and waits for healthy services.

It also generates `.secrets.env` automatically if it does not already exist.

## 5. Create The First Admin

```bash
sudo make create-admin
```

This prompts for the admin username, display name, and password, then bootstraps the first Synapse admin using the shared-secret registration API. Press Enter to keep the configured defaults.

## 6. Create A Registration Token

Interactive invite flow:

```bash
sudo make create-registration-token
```

This prompts for allowed uses and expiry in days. Press Enter to keep the defaults of `0` uses and `0` days, where `0` means no limit and no expiry.

Multi-use temporary invite:

```bash
sudo make create-registration-token USES=25 EXPIRES_DAYS=2
```

If you want to create a user directly instead of issuing a token:

```bash
sudo make create-user
```

## 7. Verify The Server

Check basic health:

```bash
sudo make doctor
sudo make status
```

Direct Compose view:

```bash
cd /opt/matrix
sudo docker compose ps
```

Check the main endpoints:

```bash
curl -fsS https://matrix.example.com/_matrix/client/versions | jq .
curl -fsS https://matrix.example.com/.well-known/matrix/client | jq .
curl -fsS https://matrix.example.com/.well-known/matrix/server | jq .
curl -I https://matrix.example.com/admin/
```

Success looks like:

- `make up` completes without timing out
- `make doctor` passes
- `/_matrix/client/versions` returns JSON
- `/admin/` returns `401 Unauthorized` before credentials
- Element Web loads at `https://matrix.example.com/`
