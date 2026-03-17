# Certificates

Certificate handling is one of the easiest ways to break the deployment. This repo does not automate certificate issuance in v1. You must provide working files yourself.

## What Files You Need

- certificate chain file, usually `fullchain.pem`
- matching private key file, usually `privkey.pem`

Expected formats:

- PEM-encoded certificate chain
- PEM-encoded private key

## Certificate Acquisition Scenarios

There are two real deployment scenarios for this repo.

## Scenario 1: The Host Server Can Access The Internet

If the homeserver itself can complete the certificate challenge, issue the certificate directly on that host.

Typical flow:

1. SSH into the Matrix host
2. install Certbot or your preferred ACME client
3. issue the certificate for `SERVER_NAME`
4. point `.env` at the resulting `fullchain.pem` and `privkey.pem`

Example with Certbot on the host:

```bash
sudo apt-get update
sudo apt-get install -y certbot
sudo certbot certonly --standalone -d matrix.example.com
```

Typical output paths:

```text
/etc/letsencrypt/live/matrix.example.com/fullchain.pem
/etc/letsencrypt/live/matrix.example.com/privkey.pem
```

Then set:

```env
TLS_CERT_PATH=/etc/letsencrypt/live/matrix.example.com/fullchain.pem
TLS_KEY_PATH=/etc/letsencrypt/live/matrix.example.com/privkey.pem
```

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
sudo certbot certonly --manual --preferred-challenges dns -d matrix.example.com
```

Certbot will ask you to create a TXT record under `_acme-challenge.matrix.example.com`.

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
sudo cp -L /etc/letsencrypt/live/matrix.example.com/fullchain.pem ~/matrix-cert-transfer/fullchain.pem
sudo cp -L /etc/letsencrypt/live/matrix.example.com/privkey.pem ~/matrix-cert-transfer/privkey.pem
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

If you can SSH directly as `root` to the Matrix host:

```bash
scp ~/matrix-cert-transfer/fullchain.pem root@your-matrix-host:/root/fullchain.pem
scp ~/matrix-cert-transfer/privkey.pem root@your-matrix-host:/root/privkey.pem
```

If you SSH as a normal user on the Matrix host instead:

```bash
scp ~/matrix-cert-transfer/fullchain.pem youruser@your-matrix-host:/tmp/fullchain.pem
scp ~/matrix-cert-transfer/privkey.pem youruser@your-matrix-host:/tmp/privkey.pem
ssh youruser@your-matrix-host
sudo mv /tmp/fullchain.pem /root/fullchain.pem
sudo mv /tmp/privkey.pem /root/privkey.pem
```

### Step 5C: Fix Permissions On The Matrix Host

On the Matrix host:

```bash
sudo chown root:root /root/fullchain.pem /root/privkey.pem
sudo chmod 644 /root/fullchain.pem
sudo chmod 600 /root/privkey.pem
```

### Step 5D: Clean Up The Temporary Copy On The Internet Machine

After you verify the files arrived on the Matrix host, remove the temporary transfer directory on the internet machine:

```bash
rm -rf ~/matrix-cert-transfer
```

### Step 5E: Point `.env` At The Copied Files

```env
TLS_CERT_PATH=/root/fullchain.pem
TLS_KEY_PATH=/root/privkey.pem
```

Important notes:

- the certificate must be issued for the exact `SERVER_NAME`
- the private key is sensitive; transfer it only over trusted channels
- if you use Let's Encrypt paths, copy the resolved files, not broken symlinks

## Where To Put Them

The repo reads whatever paths you set in `.env`:

```env
TLS_CERT_PATH=/root/fullchain.pem
TLS_KEY_PATH=/root/privkey.pem
```

During `make configure`, those files are copied into:

- `/opt/matrix/certs/fullchain.pem`
- `/opt/matrix/certs/privkey.pem`

## File Permissions

The source files must be readable by root because the install flow runs under `sudo`.

Reasonable source permissions:

```bash
sudo chown root:root /root/fullchain.pem /root/privkey.pem
sudo chmod 644 /root/fullchain.pem
sudo chmod 600 /root/privkey.pem
```

The repo then enforces safe permissions on the copied files under `/opt/matrix/certs`.

## Verify The Cert And Key Match

Run this on the VPS before `make install`:

```bash
openssl x509 -in /root/fullchain.pem -pubkey -noout | openssl pkey -pubin -outform PEM > /tmp/cert.pub
openssl pkey -in /root/privkey.pem -pubout -outform PEM > /tmp/key.pub
diff -u /tmp/cert.pub /tmp/key.pub
```

If `diff` shows no output, the certificate and key match.

Also verify the certificate contains the correct hostname:

```bash
openssl x509 -in /root/fullchain.pem -noout -text | grep -A1 "Subject Alternative Name"
```

## SCP Examples

Copy from your local machine to the VPS:

```bash
scp fullchain.pem root@your-vps:/root/fullchain.pem
scp privkey.pem root@your-vps:/root/privkey.pem
```

Copy from another Linux machine where the cert already exists:

```bash
scp /etc/letsencrypt/live/matrix.example.com/fullchain.pem root@your-vps:/root/fullchain.pem
scp /etc/letsencrypt/live/matrix.example.com/privkey.pem root@your-vps:/root/privkey.pem
```

If the source paths are symlinks, copy the real files instead:

```bash
scp "$(readlink -f /etc/letsencrypt/live/matrix.example.com/fullchain.pem)" root@your-vps:/root/fullchain.pem
scp "$(readlink -f /etc/letsencrypt/live/matrix.example.com/privkey.pem)" root@your-vps:/root/privkey.pem
```

## Common Mistakes

- wrong key for the certificate
- leaf certificate without the full chain
- cert for `chat.example.com` while `SERVER_NAME` is `matrix.example.com`
- unreadable file permissions
- symlink target missing on the VPS
- symlink copied without the real target file
- symlink loops from bad manual setup

If you use symlinks, verify the final target really exists:

```bash
readlink -f /root/fullchain.pem
readlink -f /root/privkey.pem
```

## What This Repo Does Not Automate

v1 does not:

- request certificates
- renew certificates
- integrate with Let's Encrypt
- fix broken chains
- fetch files from another machine for you

It only validates the paths, checks the cert and key match, and copies them into the runtime directory.
