# Security

This is the v1 security posture. It is practical, not magical.

## What NGINX Protects

NGINX is the public edge and is responsible for:

- TLS termination
- path routing
- serving `.well-known`
- protecting `/admin/`

## What Is Publicly Exposed

- `80/tcp`
- `443/tcp`
- `8448/tcp`
- `3478/tcp`
- `3478/udp`
- `5349/tcp`
- `${TURN_MIN_PORT}:${TURN_MAX_PORT}/udp`

PostgreSQL and the internal Synapse port are not exposed publicly.

## Generated Secrets

The repo generates these if left blank:

- `POSTGRES_PASSWORD`
- `MACAROON_SECRET_KEY`
- `FORM_SECRET`
- `REGISTRATION_SHARED_SECRET`
- `TURN_SHARED_SECRET`
- `ADMIN_UI_BASIC_AUTH_PASSWORD`
- `ADMIN_PASSWORD`

These values are written to `.secrets.env` and copied into runtime configuration as needed.

## Where Sensitive Data Lives

- `.env`
- `.secrets.env`
- `/opt/matrix/.env`
- `/etc/matrix/certs/privkey.pem`
- `/opt/matrix/auth/admin.htpasswd`
- `/opt/matrix/certs/privkey.pem`

Treat those as sensitive operational files.

## Why Postgres Is Not Exposed

PostgreSQL serves only Synapse. Exposing it publicly would add attack surface with no user-facing benefit for this deployment model.

## Why The Admin UI Has Layered Protection

Synapse Admin is only a UI for the Synapse admin API. The repo puts NGINX basic auth and optional IP filtering on `/admin/` so the browser UI itself is not casually exposed.

The Synapse admin API at `/_synapse/admin/` is not NGINX basic-auth protected. It relies on Synapse's own Bearer-token authorization, which is what the admin UI uses after login.

## What v1 Does Not Do Yet

- automatic certificate renewal
- backups
- secret vault integration
- multi-factor protection for admin UI
- fine-grained network segmentation beyond Docker/network and port exposure choices
- high-availability deployment

## Operational Recommendations

- keep basic auth enabled on `/admin/`
- set a tight IP allowlist on `/admin/` if possible
- use strong, unique admin and basic-auth passwords
- restrict SSH access
- monitor disk space
- keep image versions pinned and updated deliberately
