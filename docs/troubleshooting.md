# Troubleshooting

Use this like an ops playbook. Start with:

```bash
sudo make preflight
sudo make status
sudo make doctor
sudo make logs SERVICE=nginx
sudo make logs SERVICE=synapse
```

## `docker.sock` Or Docker Permission Problems

Symptom:

- Docker commands fail
- `docker info` fails

Check:

```bash
sudo docker info
sudo systemctl status docker
```

Fix:

- run the repo commands with `sudo`
- confirm Docker is enabled and running

## NGINX Starts But TLS Fails

Symptom:

- container starts, but HTTPS requests fail
- `nginx -t` fails during configure

Check:

- `/etc/matrix/certs/fullchain.pem`
- `/etc/matrix/certs/privkey.pem`
- file readability by root
- certificate hostname

## Certificate Permission Denied

Symptom:

- configure fails while copying or validating certs

Fix:

```bash
sudo chown root:root /etc/matrix/certs/fullchain.pem /etc/matrix/certs/privkey.pem
sudo chmod 644 /etc/matrix/certs/fullchain.pem
sudo chmod 600 /etc/matrix/certs/privkey.pem
```

## Cert And Key Mismatch

Check:

```bash
openssl x509 -in /etc/matrix/certs/fullchain.pem -pubkey -noout | openssl pkey -pubin -outform PEM > /tmp/cert.pub
openssl pkey -in /etc/matrix/certs/privkey.pem -pubout -outform PEM > /tmp/key.pub
diff -u /tmp/cert.pub /tmp/key.pub
```

If `diff` prints nothing, the certificate and key match.

## `443` Works But `8448` Fails

Likely causes:

- firewall missing `8448/tcp`
- NGINX not listening on the federation port
- federation endpoint blocked upstream

Check:

```bash
curl -fsS https://SERVER_NAME:8448/_matrix/federation/v1/version
```

## Federation Endpoint Unreachable

Check:

- public DNS resolution for `SERVER_NAME`
- certificate hostname
- `/.well-known/matrix/server`
- `8448/tcp`

## `.well-known` Wrong

Check:

```bash
curl -fsS https://SERVER_NAME/.well-known/matrix/client | jq .
curl -fsS https://SERVER_NAME/.well-known/matrix/server | jq .
```

Make sure the values match your real hostname and federation port.

## Synapse Unhealthy

Check:

```bash
sudo make logs SERVICE=synapse
sudo make logs SERVICE=postgres
```

Common causes:

- bad PostgreSQL credentials
- unreadable generated config
- broken secrets

## PostgreSQL Connection Failure

Check:

- `POSTGRES_DB`
- `POSTGRES_USER`
- `POSTGRES_PASSWORD`
- container health for `postgres`

Also inspect:

```bash
sudo make logs SERVICE=postgres
```

## Synapse Fails With Incorrect Database Collation

Symptom:

- Synapse exits with an error about PostgreSQL collation not being `C`

Why it happens:

- PostgreSQL was initialized earlier with the wrong locale
- Synapse expects a safe locale for the database cluster

Prevention:

- this repo now sets `POSTGRES_INITDB_ARGS=--locale=C --encoding=UTF8` by default for fresh installs

Important:

- changing `POSTGRES_INITDB_ARGS` later does not repair an already-initialized data directory

Fresh-install fix:

```bash
cd /opt/matrix
sudo docker compose down
sudo rm -rf /opt/matrix/data/postgres
sudo mkdir -p /opt/matrix/data/postgres
sudo chown 999:999 /opt/matrix/data/postgres
sudo chmod 700 /opt/matrix/data/postgres
sudo docker compose up -d
```

Only do that if you do not need the existing PostgreSQL data.

## Element Loads But Login Fails

Check:

- `ELEMENT_WEB_DEFAULT_HS_URL`
- `PUBLIC_BASEURL`
- `/_matrix/client/versions` availability
- Synapse admin/bootstrap status

If the web app loads but auth fails, check Synapse before touching NGINX.

## Admin UI Inaccessible

Check:

- `/admin/` returns `401` when basic auth is enabled
- `ADMIN_UI_PATH` is `/admin/`
- `ADMIN_UI_BASIC_AUTH_USER`
- `ADMIN_UI_BASIC_AUTH_PASSWORD`

## Admin UI Auth Loop

Common causes:

- wrong basic-auth credentials
- wrong `ADMIN_UI_PATH`
- bad allowlist

Try disabling the allowlist first if you are locked out by IP rules.

## Admin UI Loads But Fails After Matrix Login

Symptom:

- `/admin/` loads
- Matrix login appears to succeed
- the UI then fails when calling `/_synapse/admin/...`

Check the browser network tab:

- `/_matrix/client/v3/login` should return a normal Matrix JSON response
- `/_synapse/admin/...` should not return `401` with `WWW-Authenticate: Basic`

If `/_synapse/admin/...` is returning an NGINX basic-auth challenge, the reverse proxy is still protecting the admin API path and the browser UI will break. In the supported v1 layout, NGINX basic auth is only on `/admin/`. The API path relies on Synapse's own admin Bearer-token checks.

## Registration Token Creation Fails

Check:

- first admin exists
- `ADMIN_PASSWORD` is correct
- Synapse is reachable
- `/_synapse/admin/` is reachable and not blocked by NGINX basic auth

## TURN Misconfigured

Check:

- `TURN_PUBLIC_IP`
- `TURN_REALM`
- `TURN_MIN_PORT`
- `TURN_MAX_PORT`

Also confirm firewall rules for `3478`, `5349`, and the relay UDP range.

## Calls Fail Behind NAT

If sign-in works but calls fail:

- TURN is the likely problem
- confirm public IP is correct
- confirm relay range is open
- confirm clients can reach the TURN ports from outside

## Mirror Unreachable Or Package Install Timeout

Restricted-network path depends on your mirror actually being reachable.

Check:

- `APT_MIRROR`
- `DOCKER_REGISTRY_MIRROR`
- outbound connectivity from the VPS
- whether the apt mirror actually contains both `docker.io` and `docker-compose-v2`

## System Clock Not Synchronized

Symptom:

- preflight warns that the system clock is not synchronized

Why it matters:

- TLS validation can fail
- package operations can behave strangely
- federation can break if system time is too far off

Check:

```bash
timedatectl status
systemctl status systemd-timesyncd
```

Try:

```bash
sudo timedatectl set-ntp true
sudo systemctl restart systemd-timesyncd
timedatectl status
```

In restricted environments this may remain unsynchronized if outbound time-sync traffic is blocked. The repo warns instead of hard-failing, but you should still fix time if possible.

## Docker Image Pull Blocked

Check:

- registry mirror availability
- `IMAGE_REGISTRY_PREFIX`
- direct access to the original registry if you are not mirroring images

## Low Disk Space Or Weak VPS

Symptoms:

- slow startup
- PostgreSQL instability
- image pulls fail
- no room left on device

Check:

```bash
df -h
free -m
```

If the server is tiny, expect problems during image pulls, PostgreSQL writes, and media storage.
