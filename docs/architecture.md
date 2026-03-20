# Architecture

## Service List

- `nginx`: TLS termination, routing, `.well-known`, admin edge protection, federation listener on `8448`
- `synapse`: Matrix homeserver, client APIs, media APIs, federation APIs, native Sliding Sync support
- `postgres`: Synapse database
- `coturn`: STUN/TURN service for Matrix calling
- `element-web`: browser client
- `synapse-admin`: browser admin UI

## Public Routing Map

- `https://SERVER_NAME/` -> Element Web
- `https://SERVER_NAME/_matrix/*` -> Synapse
- `https://SERVER_NAME/_synapse/admin/*` -> Synapse admin API
- `https://SERVER_NAME/admin/` -> Synapse Admin UI
- `https://SERVER_NAME/.well-known/matrix/client` -> static JSON from NGINX
- `https://SERVER_NAME/.well-known/matrix/server` -> static JSON from NGINX
- `https://SERVER_NAME:8448` -> federation through NGINX to Synapse

## Internal Layout

All containers share one private Docker network. Only NGINX and Coturn publish host ports. Synapse and Postgres stay private.

Persistent state lives under `/opt/matrix`:

- `/opt/matrix/docker-compose.yml` and `/opt/matrix/.env` -> operational compose entrypoint
- `/opt/matrix/data/postgres` -> PostgreSQL data
- `/opt/matrix/data/synapse` -> Synapse data and media
- `/opt/matrix/data/coturn` -> Coturn state
- `/opt/matrix/config` -> active runtime configs
- `/etc/matrix/certs` -> standard source certificate files on the host
- `/opt/matrix/certs` -> copied certificate files
- `/opt/matrix/auth` -> basic-auth file
- `/opt/matrix/bin` -> copied helper scripts

## Why This Shape

NGINX was chosen because it is a simple, well-understood edge proxy for TLS termination, path routing, static `.well-known` responses, and layered protection around the admin surface.

The default deployment uses the apex domain as that single public origin. As a result, the root path on `SERVER_NAME` is reserved for Element Web rather than a separate website.

Sliding Sync does not run as a separate service because v1 relies on native Synapse support. That removes another moving part and keeps the stack smaller.

Element Web and Synapse Admin run as separate containers because they are separate web applications with different purposes, upgrade cadence, and security posture. The main client is public; the admin UI is intentionally wrapped in extra edge protection.

## `/admin/` Security Model

`/admin/` is only the browser UI. It depends on the Synapse admin API at `/_synapse/admin/`.

The extra edge protection is applied to the UI path:

- HTTP basic auth is on by default
- optional IP allowlist can be added
- no caching on admin routes
- rate limiting on `/admin/`

The admin API path itself is left to Synapse's own Bearer-token authorization. This avoids breaking the browser UI flow while still keeping the admin interface behind an extra edge gate.

## v1 Scope

Included:

- single-node deployment
- native Synapse Sliding Sync
- Element Web
- Synapse Admin
- Coturn
- registration-token onboarding
- manual TLS
- mirror-aware host installation path

Not included:

- workers
- Redis
- backups
- MAS
- bridges
- metrics stack
- S3 media storage
- automatic certificate issuance
- advanced conferencing infrastructure
