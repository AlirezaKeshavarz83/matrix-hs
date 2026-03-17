# Calls And TURN

v1 includes STUN/TURN support through Coturn. v1 does not include a full advanced conferencing stack or Element Call infrastructure.

## What Coturn Does

Coturn helps Matrix voice and video calls traverse NAT and restrictive networks.

- STUN helps a client discover network details
- TURN relays media when direct peer-to-peer paths fail

In practice, TURN is what saves calls when NAT is ugly.

## Required Ports

Open these publicly:

- `3478/tcp`
- `3478/udp`
- `5349/tcp`
- `${TURN_MIN_PORT}:${TURN_MAX_PORT}/udp`

Default relay range:

- `49160-49200/udp`

## `TURN_PUBLIC_IP`

`TURN_PUBLIC_IP` must be the VPS public IP address that remote clients can reach.

Example:

```env
TURN_PUBLIC_IP=203.0.113.10
```

Do not set this to a private Docker address.

## Shared-Secret Auth

This repo uses Coturn shared-secret mode. Synapse and Coturn share the same secret, and Synapse generates short-lived TURN credentials for clients.

This is why `TURN_SHARED_SECRET` is critical and why v1 does not need a TURN user database.

## What v1 Supports

- STUN/TURN through Coturn
- shared-secret TURN auth
- configurable relay UDP range
- TURN settings generated from `.env`

## What v1 Does Not Support

- Element Call deployment
- SFU/media server stack
- advanced conferencing infrastructure
- TURN clustering
- multi-node high availability

## Common Failure Cases

- `TURN_PUBLIC_IP` is wrong
- relay UDP range is blocked by firewall
- `3478` or `5349` is blocked
- server is behind another NAT and the public IP is not the real reachable address
- clients can sign in, but media relay fails because TURN is unreachable

If login works but calls fail, check the TURN IP and the relay UDP range before anything else.
