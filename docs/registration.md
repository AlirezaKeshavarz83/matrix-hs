# Registration

## v1 Registration Policy

v1 uses token-based registration for normal users.

- open registration is not the intended onboarding model
- registration tokens are the intended onboarding model
- the first admin account is bootstrapped separately

The relevant `.env` defaults are:

```env
SYNAPSE_ENABLE_REGISTRATION=true
SYNAPSE_REGISTRATION_REQUIRES_TOKEN=true
```

## Admin Bootstrap

The first admin is created with:

```bash
sudo make create-admin
```

This uses the Synapse shared-secret admin registration path. It is not the same as normal user sign-up.

## Create A Token

Single-use invite valid for 7 days:

```bash
sudo make create-registration-token USES=1 EXPIRES_DAYS=7
```

Short-lived multi-use token:

```bash
sudo make create-registration-token USES=10 EXPIRES_DAYS=1
```

## List Tokens

```bash
sudo make list-registration-tokens
```

## Revoke A Token

```bash
sudo make revoke-registration-token TOKEN=<token>
```

## Invite Patterns

Single-use invite:

- `USES=1`
- good for one person
- expires after a short window

Temporary batch invite:

- `USES=25`
- good for a small community rollout
- short expiry is still recommended

## Notes And Constraints

This onboarding flow depends on Synapse registration-token support and the current auth mode. v1 intentionally stays on the classic Synapse auth path and does not add MAS or MSC3861-related auth changes.
