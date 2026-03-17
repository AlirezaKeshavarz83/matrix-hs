# Admin UI

## What `/admin/` Is

`/admin/` is the Synapse Admin web interface. It is a browser UI for Synapse administration tasks such as user management, rooms, and moderation.

## Why It Is Protected By NGINX

The UI depends on the Synapse admin API at `/_synapse/admin/`. If the UI is reachable, the API path also needs to be reachable from the browser.

This repo therefore protects both paths together at the edge:

- `/admin/`
- `/_synapse/admin/`

Default protection:

- HTTP basic auth enabled
- optional IP allowlist
- rate limiting
- no caching

This extra layer exists so the Synapse admin API is not exposed naked on the public internet.

## Basic Auth Settings

Control them in `.env`:

```env
ADMIN_UI_BASIC_AUTH_ENABLED=true
ADMIN_UI_BASIC_AUTH_USER=adminpanel
ADMIN_UI_BASIC_AUTH_PASSWORD=change-me
ADMIN_UI_IP_ALLOWLIST=
```

To disable basic auth:

```env
ADMIN_UI_BASIC_AUTH_ENABLED=false
```

That removes one protection layer. Do not disable it casually.

## IP Allowlist

If `ADMIN_UI_IP_ALLOWLIST` is set, NGINX allows only those CIDR ranges.

Example:

```env
ADMIN_UI_IP_ALLOWLIST=203.0.113.10/32,198.51.100.0/24
```

## Login Flow

1. Browser requests `/admin/`
2. NGINX challenges for basic auth if enabled
3. Browser loads Synapse Admin
4. Synapse Admin talks to `/_synapse/admin/`
5. You then sign in to Synapse with the Matrix admin account created by `make create-admin`

## First-Time Admin Steps

1. Run `sudo make create-admin`
2. Open `https://SERVER_NAME/admin/`
3. Pass NGINX basic auth if enabled
4. Sign in with the Matrix admin username and password from `.env`

## Risk Notes

- disabling basic auth makes the admin API easier to reach
- a bad allowlist can lock you out
- protecting only `/admin/` but not `/_synapse/admin/` would be unsafe
- the admin account password in `.env` is operationally sensitive
