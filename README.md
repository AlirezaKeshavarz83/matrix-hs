# matrix-hs

`matrix-hs` turns a single Ubuntu 24.04 VPS into a production-oriented Matrix homeserver stack with Synapse, PostgreSQL, NGINX, Coturn, Element Web, and Synapse Admin.

It exists for environments where communication infrastructure needs to be easy to self-host and where normal installation paths may be unreliable. The goal is simple: clone the repo, provide the domain, public IP, and certificate paths, run a couple of `make` commands, and get a working Matrix server without manually stitching together six different services.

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
- TLS certificate and private key for that domain
- open ports for HTTPS, federation, and TURN
- extra mirror configuration if the server is on a restricted network

## Fastest Path

```bash
git clone <repo-url> matrix-hs
cd matrix-hs
sudo ./bootstrap.sh
make init-config
sudo make install
sudo make up
sudo make create-admin
sudo make create-user
sudo make create-registration-token
```

If your network cannot reliably reach global package repositories or container registries, read [docs/mirrors.md](docs/mirrors.md) before `make install`. In restricted environments you will often need `APT_MIRROR`, `DOCKER_REGISTRY_MIRROR`, and sometimes `IMAGE_REGISTRY_PREFIX`.

On a raw Ubuntu VM, `make` may not be installed yet. `bootstrap.sh` exists specifically to solve that first-step problem.
During bootstrap, you can directly enter an optional DNS nameserver and apt mirror for constrained networks, or press Enter to skip either one.

## Required Inputs

- `SERVER_NAME`: the public Matrix domain, for example `matrix.example.com`
- `TLS_CERT_PATH`: path to the certificate chain on the VPS
- `TLS_KEY_PATH`: path to the matching private key on the VPS
- `TURN_PUBLIC_IP`: the server public IP used by Coturn

Everything else uses defaults or is derived from `SERVER_NAME` unless you intentionally override it.

## v1 Scope

v1 includes:

- one host
- one domain
- manual TLS certificates
- native Sliding Sync in Synapse
- NGINX as the front door
- Synapse Admin protected behind NGINX
- registration tokens for user onboarding
- basic mirror support for constrained installs

v1 does not include:

- automatic Let's Encrypt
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
