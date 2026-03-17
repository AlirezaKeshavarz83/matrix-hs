# DNS And Federation

## Required DNS

At minimum, point `SERVER_NAME` at the VPS public IP.

Example:

- `A matrix.example.com -> 203.0.113.10`
- `AAAA matrix.example.com -> 2001:db8::10` if you use IPv6

## `SERVER_NAME` Rules

`SERVER_NAME` is the Matrix server name used by Synapse and federation.

Example:

```env
SERVER_NAME=matrix.example.com
```

Use one stable hostname. Do not set it to an IP address.

## `PUBLIC_BASEURL` Rules

`PUBLIC_BASEURL` must match the main public HTTPS URL and must end with a trailing slash:

```env
PUBLIC_BASEURL=https://matrix.example.com/
```

In this repo, it must match `https://SERVER_NAME/`.

## Why Port `8448` Matters

Matrix federation commonly uses `8448/tcp`. Other homeservers contact your server there unless delegation changes the target.

This repo exposes:

- `443/tcp` for users and clients
- `8448/tcp` for federation

## `.well-known`

`/.well-known/matrix/server` tells other homeservers which host and port to use for federation.

In this repo it returns:

```json
{"m.server":"matrix.example.com:8448"}
```

`/.well-known/matrix/client` tells Matrix clients which homeserver URL to use.

In this repo it points clients at the same main HTTPS origin.

## Same-Domain Federation Model

v1 keeps everything on one domain:

- Element Web on `/`
- Matrix APIs on `/_matrix/`
- admin UI on `/admin/`
- federation on `:8448`

This avoids extra DNS records and keeps the install surface smaller.

## Local Tests

Test the client well-known response:

```bash
curl -fsS https://matrix.example.com/.well-known/matrix/client | jq .
```

Test the server well-known response:

```bash
curl -fsS https://matrix.example.com/.well-known/matrix/server | jq .
```

Test the federation endpoint:

```bash
curl -fsS https://matrix.example.com:8448/_matrix/federation/v1/version | jq .
```

Test from the host itself:

```bash
sudo make doctor
```

## Common Federation Failures

- `443` works but `8448` is blocked by firewall
- `SERVER_NAME` does not resolve publicly
- `PUBLIC_BASEURL` does not match `SERVER_NAME`
- certificate does not match the server name
- `.well-known/matrix/server` points to the wrong host or port
- NGINX is serving clients correctly on `443` but federation path is not reachable on `8448`

If clients can connect but other homeservers cannot federate, check `8448`, the certificate hostname, and the server well-known response first.
