# Mirrors

This project is designed to keep working in restricted or partially degraded networks. That is why mirror support is part of the product, not an afterthought.

## Why Mirrors Exist Here

Normal package repositories, container registries, and plugin downloads are often unreliable in constrained environments. The restricted-network install path reduces dependence on those direct upstreams.

## Supported Mirror-Related Variables

- `APT_MIRROR`
- `DOCKER_REGISTRY_MIRROR`

## What Each One Does

- `APT_MIRROR`
  Rewrites Ubuntu package sources to use your chosen mirror.
- `DOCKER_REGISTRY_MIRROR`
  Writes Docker daemon mirror configuration to `/etc/docker/daemon.json`.

## Apt Mirror Configuration

Example:

```env
APT_MIRROR=http://mirror-linux.runflare.com
```

If the VM is so minimal that even `make` is missing, enter the same mirrors in the interactive bootstrap prompt. The bootstrap script asks for an optional apt mirror base URL and an optional Docker registry mirror URL before it installs the pre-`make` packages.

The installer rewrites Ubuntu archive and security sources to use that base mirror.

## Docker Registry Mirror

Example:

```env
DOCKER_REGISTRY_MIRROR=https://mirror-docker.runflare.com/
```

This affects Docker image pulls by configuring the daemon.

## npm, pip, And Other Dependency Mirrors

Not relevant in v1. This repo does not build a Node or Python application on the host as part of installation. The mirror surface in v1 is focused on apt and Docker pulls.

## Fallback Behavior

- if mirrors are configured and reachable, the installer uses them
- `docker-compose-v2` is installed from apt alongside `docker.io`
- if your registry mirror does not mirror a required image, pulls still fail

## Example Restricted-Network Setup

```env
APT_MIRROR=http://mirror-linux.runflare.com
DOCKER_REGISTRY_MIRROR=https://mirror-docker.runflare.com/
```
