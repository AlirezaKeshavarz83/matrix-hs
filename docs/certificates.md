# Certificates

Certificate handling is one of the easiest ways to break the deployment. This repo does not automate certificate issuance in v1, but it does standardize where imported certs live on the host.

## What Files You Need

- certificate chain file, usually `fullchain.pem`
- matching private key file, usually `privkey.pem`

Expected formats:

- PEM-encoded certificate chain
- PEM-encoded private key

## Standard Host Path

This repo expects the source certificate files at:

- `/etc/matrix/certs/fullchain.pem`
- `/etc/matrix/certs/privkey.pem`

You do not configure these paths in `.env`.

The normal flow is:

1. place or send the certificate files to `/etc/matrix/certs`
2. run `sudo make install-certs`
3. run `sudo make install`
4. run `sudo make up`

The install flow then copies those source files into `/opt/matrix/certs` for the running NGINX container.

## Certificate Acquisition Scenarios

There are two real deployment scenarios for this repo.

## Scenario 1: The Host Server Can Access The Internet

If the homeserver itself can complete the certificate challenge, issue the certificate directly on that host.

Typical flow:

1. SSH into the Matrix host
2. install Certbot or your preferred ACME client
3. issue the certificate for `SERVER_NAME`
4. install the resulting `fullchain.pem` and `privkey.pem` into `/etc/matrix/certs/`

Example with Certbot on the host:

```bash
sudo apt-get update
sudo apt-get install -y certbot
sudo certbot certonly --standalone -d example.com
```

Typical output paths:

```text
/etc/letsencrypt/live/example.com/fullchain.pem
/etc/letsencrypt/live/example.com/privkey.pem
```

Then install them on the host:

```bash
sudo make install-certs CERT=/etc/letsencrypt/live/example.com/fullchain.pem KEY=/etc/letsencrypt/live/example.com/privkey.pem
```

In the default topology, the certificate must cover the apex domain because the web client, Matrix APIs, `.well-known`, and federation hostname all use `example.com`.

This is the simpler path when the host can reach certificate services and complete the challenge.

## Scenario 2: The Host Server Cannot Access The Internet Reliably

If the homeserver is under network constraints and cannot complete the challenge, issue the certificate on a second machine that does have normal internet access, then copy the files to the host server.

In this setup:

- the Matrix host is the machine that will run Synapse
- the internet machine is only used to obtain the certificate
- after issuance, you move `fullchain.pem` and `privkey.pem` from the internet machine to the Matrix host

### How The Internet Machine Can Issue The Certificate

The supported remote issuance path in this repo is DNS challenge on the internet machine.

### Scenario 2: DNS Challenge On The Internet Machine

Use this if you control DNS and do not want to move the main hostname temporarily.

Generic manual Certbot flow on the internet machine:

```bash
sudo certbot certonly --manual --preferred-challenges dns -d example.com
```

Certbot will ask you to create a TXT record under `_acme-challenge.example.com`.

General flow:

1. run Certbot on the internet machine
2. create the TXT record in your DNS provider panel
3. wait for propagation
4. let Certbot finish
5. copy `fullchain.pem` and `privkey.pem` to the Matrix host

### Copy From The Internet Machine To The Matrix Host

Do not assume your normal user can read `/etc/letsencrypt` directly. On many systems those files or their parent directories are root-owned.

The safest blind-follow path is:

1. resolve and copy the certificate files into a temporary directory you control on the internet machine
2. lock down the private key permissions there
3. transfer those temporary files to the Matrix host
4. delete the temporary copies

### Step 5A: Prepare Transfer Files On The Internet Machine

On the internet machine:

```bash
mkdir -p ~/matrix-cert-transfer
sudo cp -L /etc/letsencrypt/live/example.com/fullchain.pem ~/matrix-cert-transfer/fullchain.pem
sudo cp -L /etc/letsencrypt/live/example.com/privkey.pem ~/matrix-cert-transfer/privkey.pem
sudo chown "$USER":"$USER" ~/matrix-cert-transfer/fullchain.pem ~/matrix-cert-transfer/privkey.pem
chmod 644 ~/matrix-cert-transfer/fullchain.pem
chmod 600 ~/matrix-cert-transfer/privkey.pem
```

Why `cp -L`:

- Let's Encrypt paths are often symlinks
- `cp -L` copies the real file contents instead of the symlink itself

Verify the files now exist:

```bash
ls -l ~/matrix-cert-transfer
```

You should see:

- `~/matrix-cert-transfer/fullchain.pem`
- `~/matrix-cert-transfer/privkey.pem`

### Step 5B: Transfer The Files To The Matrix Host

From the machine that currently has the files:

```bash
make send-certs \
  CERT=~/matrix-cert-transfer/fullchain.pem \
  KEY=~/matrix-cert-transfer/privkey.pem \
  TARGET=youruser@your-matrix-host
ssh youruser@your-matrix-host
sudo make install-certs
```

If you do not use `make send-certs`, you can copy the files there yourself and then run:

```bash
ssh youruser@your-matrix-host
sudo make install-certs CERT=/path/to/fullchain.pem KEY=/path/to/privkey.pem
```

`make send-certs` only places the files on the remote host. `make install-certs` is the step that validates them and normalizes ownership and permissions.

### Step 5C: Clean Up The Temporary Copy On The Internet Machine

After you verify the files arrived on the Matrix host, remove the temporary transfer directory on the internet machine:

```bash
rm -rf ~/matrix-cert-transfer
```

Important notes:

- the certificate must be issued for the exact `SERVER_NAME`
- the private key is sensitive; transfer it only over trusted channels
- if you use Let's Encrypt paths, copy the resolved files, not broken symlinks

## Where To Put Them

During `make configure`, the source files are copied from `/etc/matrix/certs` into:

- `/opt/matrix/certs/fullchain.pem`
- `/opt/matrix/certs/privkey.pem`

## File Permissions

The source files must be readable by root because the install flow runs under `sudo`.

Reasonable source permissions:

```bash
sudo chown root:root /etc/matrix/certs/fullchain.pem /etc/matrix/certs/privkey.pem
sudo chmod 644 /etc/matrix/certs/fullchain.pem
sudo chmod 600 /etc/matrix/certs/privkey.pem
```

The repo then enforces safe permissions on the copied files under `/opt/matrix/certs`.

## Verify The Cert And Key Match

Run this on the VPS before `make install`:

```bash
openssl x509 -in /etc/matrix/certs/fullchain.pem -pubkey -noout | openssl pkey -pubin -outform PEM > /tmp/cert.pub
openssl pkey -in /etc/matrix/certs/privkey.pem -pubout -outform PEM > /tmp/key.pub
diff -u /tmp/cert.pub /tmp/key.pub
```

If `diff` shows no output, the certificate and key match.

Also verify the certificate contains the correct hostname:

```bash
openssl x509 -in /etc/matrix/certs/fullchain.pem -noout -text | grep -A1 "Subject Alternative Name"
```

## Copy Examples

If the files already exist on the VPS:

```bash
sudo make install-certs CERT=/path/to/fullchain.pem KEY=/path/to/privkey.pem
```

If the files are already at `/etc/matrix/certs/`:

```bash
sudo make install-certs
```

If the files are on another machine:

```bash
make send-certs CERT=/path/to/fullchain.pem KEY=/path/to/privkey.pem TARGET=youruser@your-vps
ssh youruser@your-vps
sudo make install-certs
```

If the source paths are symlinks, resolve them before sending:

```bash
make send-certs \
  CERT="$(readlink -f /etc/letsencrypt/live/example.com/fullchain.pem)" \
  KEY="$(readlink -f /etc/letsencrypt/live/example.com/privkey.pem)" \
  TARGET=youruser@your-vps
```

## Wildcard Guidance

An apex-only certificate is still supported.

If you want one certificate for both the apex and wildcard hostnames, the certificate should include both:

- `example.com`
- `*.example.com`

`*.example.com` alone does not cover `example.com`.

The storage path does not affect wildcard support. A wildcard certificate can still be installed as:

- `/etc/matrix/certs/fullchain.pem`
- `/etc/matrix/certs/privkey.pem`

## Common Mistakes

- wrong key for the certificate
- leaf certificate without the full chain
- cert does not cover `SERVER_NAME`
- unreadable file permissions
- symlink target missing on the VPS
- symlink copied without the real target file
- symlink loops from bad manual setup

If you use symlinks, verify the final target really exists:

```bash
readlink -f /path/to/fullchain.pem
readlink -f /path/to/privkey.pem
```

## What This Repo Does Not Automate

v1 does not:

- request certificates
- renew certificates
- integrate with Let's Encrypt
- fix broken chains
- automate ACME DNS record creation or challenge completion

It standardizes the host path under `/etc/matrix/certs`, provides optional placement with `make send-certs`, requires `make install-certs` as the local activation step, checks the cert and key match during `make install-certs` and preflight, and copies them into the runtime directory.
