# Config Reference

This is the user-facing configuration reference. Normal setup should only require a small `.env`. Passwords and shared secrets are generated into `.secrets.env`.

## Core

| Variable | Default | Required | Example | Affects | Common mistakes |
| --- | --- | --- | --- | --- | --- |
| `SERVER_NAME` | none | yes | `matrix.example.com` | Synapse server name, routing, TURN URIs | using an IP instead of a hostname |
| `TURN_PUBLIC_IP` | none | yes | `203.0.113.10` | Coturn external address | using a private or Docker IP |
| `TLS_CERT_PATH` | none | yes | `/root/fullchain.pem` | NGINX certificate copy source | giving the leaf cert instead of full chain |
| `TLS_KEY_PATH` | none | yes | `/root/privkey.pem` | NGINX key copy source | wrong key or unreadable permissions |

## Derived And Defaulted Values

These are derived from `SERVER_NAME` or use safe defaults. Most users should not need to touch them.

| Variable | Default | Required | Example | Affects | Common mistakes |
| --- | --- | --- | --- | --- | --- |
| `PUBLIC_BASEURL` | derived from `SERVER_NAME` | no | `https://matrix.example.com/` | public Matrix base URL | overriding it and breaking same-domain assumptions |
| `TURN_REALM` | derived from `SERVER_NAME` | no | `matrix.example.com` | TURN realm | overriding it without a reason |
| `ELEMENT_WEB_DEFAULT_HS_URL` | derived from `SERVER_NAME` | no | `https://matrix.example.com` | Element Web homeserver target | mismatch with public URL |
| `SYNAPSE_ADMIN_HOMESERVER` | derived from `SERVER_NAME` | no | `https://matrix.example.com` | Synapse Admin homeserver target | mismatch with public URL |
| `TZ` | `UTC` | no | `Asia/Tehran` | container timezone | expecting it to affect networking |
| `ADMIN_LOCALPART` | `admin` | no | `admin` | initial admin username | changing it after bootstrap and forgetting |
| `ADMIN_DISPLAY_NAME` | `Server Admin` | no | `Server Admin` | admin display name | none |
| `TURN_MIN_PORT` | `49160` | no | `49160` | relay range start | changing it without opening the firewall |
| `TURN_MAX_PORT` | `49200` | no | `49200` | relay range end | shrinking it too far |

## Generated Secrets In `.secrets.env`

These are created automatically by `make configure` and `make up`.

| Variable | Default | Required | Example | Affects | Common mistakes |
| --- | --- | --- | --- | --- | --- |
| `POSTGRES_PASSWORD` | generated | no | generated | PostgreSQL auth | deleting it after first deployment |
| `MACAROON_SECRET_KEY` | generated | no | generated | Synapse auth/session secret | rotating it casually |
| `FORM_SECRET` | generated | no | generated | Synapse form signing | leaving it inconsistent across redeploys |
| `REGISTRATION_SHARED_SECRET` | generated | no | generated | admin bootstrap API | changing it after bootstrap |
| `TURN_SHARED_SECRET` | generated | no | generated | Synapse/Coturn shared auth | mismatch breaks calling |
| `ADMIN_UI_BASIC_AUTH_PASSWORD` | generated | no | generated | NGINX basic-auth password | losing it after generation |
| `ADMIN_PASSWORD` | generated | no | generated | first Matrix admin password | not storing it safely |

## Advanced Overrides

These are still supported, but they are advanced settings rather than normal setup inputs.

| Variable | Default | Required | Example | Affects | Common mistakes |
| --- | --- | --- | --- | --- | --- |
| `NGINX_HTTP_PORT` | `80` | no | `80` | HTTP redirect listener | conflicting with another web server |
| `NGINX_HTTPS_PORT` | `443` | no | `443` | main HTTPS listener | forgetting firewall rules |
| `NGINX_FEDERATION_PORT` | `8448` | no | `8448` | federation listener | opening `443` but not `8448` |
| `SYNAPSE_HTTP_PORT` | `8008` | no | `8008` | internal Synapse listener | changing it without understanding proxy config |
| `POSTGRES_DB` | `synapse` | no | `synapse` | PostgreSQL database name | mismatching old state |
| `POSTGRES_USER` | `synapse` | no | `synapse` | PostgreSQL username | mismatching stored database state |
| `POSTGRES_PORT` | `5432` | no | `5432` | internal PostgreSQL port | unnecessary changes |
| `POSTGRES_INITDB_ARGS` | `--locale=C --encoding=UTF8` | no | `--locale=C --encoding=UTF8` | initial PostgreSQL cluster locale and encoding | changing it after first init does not fix an existing data directory |
| `SYNAPSE_REPORT_STATS` | `no` | no | `no` | Synapse usage stats setting | expecting this to affect federation |
| `SYNAPSE_ENABLE_REGISTRATION` | `true` | no | `true` | whether registration exists at all | turning it off and expecting tokens to work |
| `SYNAPSE_REGISTRATION_REQUIRES_TOKEN` | `true` | no | `true` | token-gated onboarding | setting `false` and accidentally opening registration |
| `SYNAPSE_ALLOW_GUEST_ACCESS` | `false` | no | `false` | guest access | enabling it casually |
| `SYNAPSE_ENABLE_FEDERATION` | `true` | no | `true` | federation behavior | disabling it and expecting remote connectivity |
| `SYNAPSE_ENABLE_MEDIA_REPO` | `true` | no | `true` | media repository | disabling it without alternate storage design |
| `ADMIN_UI_ENABLED` | `true` | no | `true` | intended admin UI exposure | assuming it fully removes the container path logic |
| `ADMIN_UI_PATH` | `/admin/` | no | `/admin/` | NGINX admin UI route | missing leading or trailing slash |
| `ADMIN_UI_BASIC_AUTH_ENABLED` | `true` | no | `true` | edge auth layer | disabling it casually |
| `ADMIN_UI_BASIC_AUTH_USER` | `adminpanel` | no | `adminpanel` | basic-auth username | forgetting browser caches old credentials |
| `ADMIN_UI_IP_ALLOWLIST` | empty | no | `203.0.113.10/32` | allowed admin source IPs | locking yourself out |
| `ELEMENT_WEB_DEFAULT_IS_URL` | empty | no | empty | identity server URL | setting stale identity server values |
| `ELEMENT_WEB_BRAND` | `Matrix` | no | `Community Matrix` | Element Web branding | expecting larger theme changes |

## Restricted Network

| Variable | Default | Required | Example | Affects | Common mistakes |
| --- | --- | --- | --- | --- | --- |
| `RESTRICTED_NETWORK_MODE` | `false` | no | `true` | install behavior and expectations | turning it on without mirrors or local Compose binary |
| `APT_MIRROR` | empty | no | `http://mirror-linux.runflare.com` | Ubuntu package source rewrite | using a mirror root that does not match Ubuntu layout |
| `DOCKER_REGISTRY_MIRROR` | empty | no | `https://mirror-docker.runflare.com/` | Docker daemon image pulls | assuming it also rewrites explicit image names |
| `IMAGE_REGISTRY_PREFIX` | empty | no | `registry.example.com` | compose image reference rewriting | setting it when the mirrored images do not actually exist |
| `DOCKER_COMPOSE_BINARY_PATH` | empty | no | `/root/docker-compose-linux-x86_64` | local Compose plugin installation | wrong file, wrong architecture, or not executable |
