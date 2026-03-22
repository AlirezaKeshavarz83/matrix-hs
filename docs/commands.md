# Commands

This repo is operated through `make`.

Before `make`, a raw Ubuntu VM may need the bootstrap layer:

```bash
sudo ./bootstrap.sh
```

That script installs the small pre-`make` toolchain and interactively asks for the constrained-network inputs first: an optional `systemd-resolved` nameserver, an optional apt mirror, and an optional Docker registry mirror.

After `make configure` or `make up`, you can also work directly from:

```bash
cd /opt/matrix
sudo docker compose ps
```

That directory contains both `docker-compose.yml` and the operational `.env` file.

## Core Lifecycle

| Command | What it does | Safe to re-run | Example | Expected result | Common failures |
| --- | --- | --- | --- | --- | --- |
| `make help` | lists supported targets | yes | `make help` | command summary printed | none |
| `make init-config` | creates a minimal `.env` interactively | yes | `make init-config` | `.env` written with core inputs | existing `.env` already present |
| `make gen-certs` | issues an apex + wildcard certificate with Certbot manual DNS challenge on an internet-connected machine | yes | `make gen-certs` | Let’s Encrypt files created and local metadata saved for later `send-certs` use | missing `certbot`, DNS challenge not completed, wrong apex guess |
| `make install` | creates layout, installs packages, configures mirrors, enables service, runs preflight | yes | `sudo make install` | host prepared for deployment after certs are already activated | missing mirrors, missing certs, missing apt packages, unsupported OS |
| `make install-certs` | validates and installs certs into `/etc/matrix/certs` on the host | yes | `sudo make install-certs` or `sudo make install-certs CERT=/path/to/fullchain.pem KEY=/path/to/privkey.pem` | standard source cert files installed with safe permissions | missing files, key mismatch |
| `make preflight` | validates env, certs, ports, and Docker reachability | yes | `sudo make preflight` | prints success or exits with a clear error | cert mismatch, ports in use, bad base URL |
| `make configure` | generates secrets, renders config, validates config | yes | `sudo make configure` | active runtime files under `/opt/matrix/config` and `/opt/matrix/.env` | missing source certs, invalid nginx config, missing env |
| `make up` | configures and starts the stack | yes | `sudo make up` | healthy containers | image pull failure, bad config, unhealthy services |
| `make down` | stops the stack | yes | `sudo make down` | containers stopped | Docker not running |
| `make restart` | restarts the stack | yes | `sudo make restart` | containers recreated and healthy | same as `up` |
| `make status` | shows compose status | yes | `sudo make status` | container state list | Docker unavailable |
| `make logs` | tails logs, optional single service | yes | `sudo make logs SERVICE=synapse` | recent logs | bad service name |
| `make doctor` | runs runtime diagnostics | yes | `sudo make doctor` | endpoint checks and config checks pass | federation, admin auth, TURN, or TLS issues |
| `make send-certs` | copies local certs into `/etc/matrix/certs` on a remote host | yes | `make send-certs TARGET=user@host` after `make gen-certs`, or `make send-certs CERT=/path/to/fullchain.pem KEY=/path/to/privkey.pem TARGET=user@host` | remote host receives the files; then run `sudo make install-certs` there | missing saved cert state, SSH/SCP failure, missing target directory permissions |

## Admin And Registration

| Command | What it does | Safe to re-run | Example | Expected result | Common failures |
| --- | --- | --- | --- | --- | --- |
| `make create-admin` | bootstraps the first Synapse admin | usually once | `sudo make create-admin` | interactive prompts for username, display name, and password; then admin account created | wrong shared secret, API unreachable |
| `make create-user` | creates a normal Matrix user through the admin API | yes | `sudo make create-user` | interactive prompts for username, display name, and password; then user account created | wrong admin password, admin API inaccessible |
| `make create-registration-token` | creates a new registration token | yes | `sudo make create-registration-token` | interactive prompts for uses and expiry, defaulting to `0` for both where `0` means no limit/no expiry, then prints token | wrong admin password, Synapse admin API inaccessible |
| `make list-registration-tokens` | lists registration tokens | yes | `sudo make list-registration-tokens` | JSON output | admin auth failure |
| `make revoke-registration-token` | revokes one token | yes | `sudo make revoke-registration-token` | shows current tokens and prompts for which one to revoke | missing or wrong token |

## Image And Cleanup

| Command | What it does | Safe to re-run | Example | Expected result | Common failures |
| --- | --- | --- | --- | --- | --- |
| `make pull` | pulls pinned images | yes | `sudo make pull` | updated local images | registry blocked |
| `make update` | pulls images and refreshes the stack | yes | `sudo make update` | stack restarted on new images | unhealthy container after update |
| `make clean` | removes runtime config files under `/opt/matrix/config` | use carefully | `sudo make clean` | runtime config files removed | running this while troubleshooting config drift |
| `make uninstall` | stops stack and removes systemd wiring, leaves data | use carefully | `sudo make uninstall` | service disabled | Docker unavailable |

## Notes

- Run host-side commands with `sudo`.
- `make send-certs` normally runs as your local user, not local root.
- `make gen-certs` and `make send-certs` are intended for the internet-connected helper machine.
- `make up` already runs configure logic.
- `make clean` does not delete database or media data.
- `make uninstall` leaves `/opt/matrix` data in place.
