# Quickstart

This is the shortest practical path. It assumes:

- Ubuntu 24.04
- a VPS with SSH and `sudo`
- a domain already pointing at the VPS
- certificate and key files available on the host or another machine

## 1. Clone The Repo

```bash
git clone <repo-url> matrix-hs
cd matrix-hs
sudo ./bootstrap.sh
make init-config
```

`bootstrap.sh` installs the pre-`make` prerequisites only:

- `make`
- `python3`
- `ca-certificates`
- `curl`
- `git`

It also directly prompts for the constrained-network inputs most users care about first:

- optional DNS nameserver for `systemd-resolved`
- optional apt mirror base URL
- optional Docker registry mirror URL

Press Enter to skip any of them. If you do set a DNS nameserver, bootstrap writes it to `systemd-resolved`, restarts the service, and then checks whether `google.com` resolves.

## 2. Edit `.env`

Set at minimum:

```env
SERVER_NAME=example.com
TURN_PUBLIC_IP=203.0.113.10
```

The default deployment puts Matrix on the apex domain itself. `https://example.com/` serves Element Web, so do not plan on a separate website at the apex in this topology.

If the server is on a restricted network, also set:

```env
APT_MIRROR=http://mirror-linux.runflare.com
DOCKER_REGISTRY_MIRROR=https://mirror-docker.runflare.com/
```

## 3. Place The Certificates On The Host

Certificates must be installed at:

```text
/etc/matrix/certs/fullchain.pem
/etc/matrix/certs/privkey.pem
```

If the files are already on the VPS:

```bash
sudo make install-certs CERT=/path/to/fullchain.pem KEY=/path/to/privkey.pem
```

If the files must be issued on another machine:

<table>
<tr>
<th>Host Device</th>
<th>Internet Device</th>
</tr>
<tr>
<td>

```bash
ssh youruser@your-vps
sudo make install-certs
```

</td>
<td>

```bash
git clone <repo-url> matrix-hs
cd matrix-hs
./bootstrap.sh
make gen-certs
make send-certs TARGET=youruser@your-vps
```

</td>
</tr>
</table>

If you copied the files into `/etc/matrix/certs/` manually, still run:

```bash
sudo make install-certs
```

If you want to bypass the saved `gen-certs` result, the explicit form still works:

```bash
make send-certs CERT=/path/to/fullchain.pem KEY=/path/to/privkey.pem TARGET=youruser@your-vps
```

## 4. Install Host Prerequisites

```bash
sudo make install
```

What this does:

- creates `/opt/matrix`
- installs host packages
- installs Docker and Docker Compose v2 from Ubuntu packages
- configures optional apt and Docker mirrors
- keeps generated passwords and secrets out of `.env`
- enables the systemd unit
- runs preflight checks

## 5. Start The Stack

```bash
sudo make up
```

This runs configure, renders config files, validates them, starts containers, and waits for healthy services.

It also generates `.secrets.env` automatically if it does not already exist.

## 6. Create The First Admin

```bash
sudo make create-admin
```

This prompts for the admin username, display name, and password, then bootstraps the first Synapse admin using the shared-secret registration API. Press Enter to keep the configured defaults.

## 7. Create A Registration Token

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

## 8. Verify The Server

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
curl -fsS https://example.com/_matrix/client/versions | jq .
curl -fsS https://example.com/.well-known/matrix/client | jq .
curl -fsS https://example.com/.well-known/matrix/server | jq .
curl -I https://example.com/admin/
```

Success looks like:

- `make up` completes without timing out
- `make doctor` passes
- `/_matrix/client/versions` returns JSON
- `/admin/` returns `401 Unauthorized` before credentials
- Element Web loads at `https://example.com/`

Changing `SERVER_NAME` later changes Matrix identity. `@alice:example.com` and `@alice:matrix.example.com` are different MXIDs.
