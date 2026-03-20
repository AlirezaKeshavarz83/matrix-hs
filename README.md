# matrix-hs

`matrix-hs` turns a single Ubuntu 24.04 VPS into a production-oriented Matrix homeserver stack with Synapse, PostgreSQL, NGINX, Coturn, Element Web, and Synapse Admin.

It exists for environments where communication infrastructure needs to be easy to self-host and where normal installation paths may be unreliable. The goal is simple: clone the repo, provide the domain and public IP, place certificates at the documented host path, run a couple of `make` commands, and get a working Matrix server without manually stitching together six different services.

If DNS and TLS are already prepared, the first deployment path is minutes, not hours.

## What You Get

- Synapse homeserver with PostgreSQL
- NGINX reverse proxy for client traffic and federation
- Element Web on the same domain
- Synapse Admin at `/admin/`
- Coturn for STUN/TURN support
- self-contained runtime under `/opt/matrix`
- Docker-based service management
- health checks and `make doctor`
- registration-token workflow for onboarding
- restricted-network knobs for apt and registry mirrors
- direct `docker compose` management from `/opt/matrix`

## What You Need

- Ubuntu 24.04 VPS
- SSH access with `sudo`
- one domain name pointing to the VPS
- TLS certificate and private key for that domain, installed at `/etc/matrix/certs/`
- open ports for HTTPS, federation, and TURN
- extra mirror configuration if the server is on a restricted network

## Fastest Path

If the certificate must be issued on a second machine, use this split flow:

<table>
<tr>
<th>Internet Device</th>
<th>Host Device</th>
</tr>
<tr>
<td>

```bash
git clone <repo-url> matrix-hs
cd matrix-hs
./bootstrap.sh
make gen-certs
make send-certs TARGET=youruser@your-vps
```

</td>
<td>

```bash
ssh youruser@your-vps
git clone <repo-url> matrix-hs
cd matrix-hs
sudo ./bootstrap.sh
make init-config
sudo make install-certs
sudo make install
sudo make up
sudo make create-admin
sudo make create-user
sudo make create-registration-token
```

</td>
</tr>
</table>

If the certificate files are already on the host, skip the internet-device column and run:

```bash
sudo make install-certs CERT=/path/to/fullchain.pem KEY=/path/to/privkey.pem
```

If your network cannot reliably reach global package repositories or container registries, read [docs/mirrors.md](docs/mirrors.md) before `make install`. In restricted environments you will often need `APT_MIRROR`, `DOCKER_REGISTRY_MIRROR`, and sometimes `IMAGE_REGISTRY_PREFIX`.

On a raw Ubuntu VM, `make` may not be installed yet. `bootstrap.sh` exists specifically to solve that first-step problem.
During bootstrap, you can directly enter an optional DNS nameserver and apt mirror for constrained networks, or press Enter to skip either one.

## Required Inputs

- `SERVER_NAME`: the public Matrix domain, for example `example.com`
- `TURN_PUBLIC_IP`: the server public IP used by Coturn

Everything else uses defaults or is derived from `SERVER_NAME` unless you intentionally override it.

The source certificate files are standardized and no longer configured through `.env`:

- `/etc/matrix/certs/fullchain.pem`
- `/etc/matrix/certs/privkey.pem`

Place the files there before `sudo make install`. If they are missing, `make install` will stop at preflight and tell you to populate that directory first.

You can either:

- copy them there yourself, then run `sudo make install-certs`, then `sudo make install`
- run `make gen-certs`, then `make send-certs TARGET=...` from another machine, then run `sudo make install-certs` on the host
- run `sudo make install-certs CERT=... KEY=...` on the host if the source files are already present elsewhere on that machine
- run `sudo make install-certs` with no args if the files are already at `/etc/matrix/certs/`

The default topology uses the apex domain directly:

- `https://example.com/` serves Element Web
- `https://example.com/admin/` serves Synapse Admin
- `https://example.com:8448` serves federation

That means the apex root is occupied by Matrix in the default deployment. If you need a separate website on `example.com/`, that is a different topology and is outside v1 scope.

Changing `SERVER_NAME` changes Matrix identity. A server at `example.com` issues MXIDs like `@alice:example.com`; existing users on `@alice:matrix.example.com` are a different namespace and are not migrated by this repo.

## v1 Scope

v1 includes:

- one host
- one domain
- manual DNS-challenge certificate issuance helper
- native Sliding Sync in Synapse
- NGINX as the front door
- Synapse Admin protected behind NGINX
- registration tokens for user onboarding
- basic mirror support for constrained installs

v1 does not include:

- automatic DNS-provider ACME integration
- unattended certificate renewal
- backups
- workers or horizontal scaling
- Redis
- MAS
- bridges
- Prometheus/Grafana
- S3 media storage
- advanced conferencing stack or Element Call infrastructure

## Documentation

- [Quickstart](docs/quickstart.md)
- [Architecture](docs/architecture.md)
- [Certificates](docs/certificates.md)
- [DNS And Federation](docs/dns-federation.md)
- [Calls And TURN](docs/calls-turn.md)
- [Admin UI](docs/admin-ui.md)
- [Registration](docs/registration.md)
- [Mirrors](docs/mirrors.md)
- [Config Reference](docs/config-reference.md)
- [Commands](docs/commands.md)
- [Security](docs/security.md)
- [Troubleshooting](docs/troubleshooting.md)
- [FAQ](docs/faq.md)
