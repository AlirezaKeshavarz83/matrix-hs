# FAQ

## Why Manual Certificates?

Because v1 optimizes for predictable deployment and avoids shipping DNS-provider automation before the base stack is solid.

## Why Not Automatic Let's Encrypt?

This repo now helps with manual Certbot DNS challenge, but not provider APIs or unattended renewal. Full automation adds more moving parts, DNS assumptions, and edge cases.

## Why NGINX?

It is a stable and familiar reverse proxy for TLS termination, routing, and admin-path protection.

## Why No Workers?

v1 is a single-node deployment focused on simplicity and reliable first install.

## Why No Backups Yet?

Backups matter, but shipping a half-designed backup story would be worse than being explicit that it is not in scope yet.

## Why Registration Tokens Instead Of Open Registration?

Because they give a controlled onboarding path without leaving public registration open.

## Why Same Domain For Everything?

It keeps DNS, certificates, and the install surface smaller.

## Why Does This Rely On Mirrors?

Because the target environment may not have stable access to upstream package repositories or container registries.

## Can I Use Another Distro?

Not as a supported target in v1. The repo is built for Ubuntu 24.04 first.

## Can I Migrate An Existing Synapse Install?

Not automatically. v1 is designed first around fresh deployment. Existing-instance migration needs deliberate planning around database, media, signing keys, and DNS.
