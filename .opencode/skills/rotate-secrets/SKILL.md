---
name: rotate-secrets
description: Use when rotating or updating secrets: Tailscale auth keys (per-host and CI), the admin password hash, the GitHub deploy key, GitHub secrets, or sops recipients. Edit secrets only with sops; never decrypt into git.
---

# rotate-secrets

Rotate or update cluster secrets.

## Rules

- Edit secrets only with `sops`. Never write plaintext secrets to disk or commit them.
- Leave staging, commits, and PR creation to `open-pr`; do not run git commands here.
- The cluster age key is repo-root `keys/age-key.txt`. Under direnv, `.envrc` exports it as `SOPS_AGE_KEY_FILE`. Override it in `.env`; see `.env.example`. Plain `nix develop` does not set it. When setting it explicitly, use `SOPS_AGE_KEY_FILE="$PWD/keys/age-key.txt"`.
- Secret files are nested YAML. The `tailscale` key holds `auth-key`, and the `users` key holds `<username>`, which holds `hashed-password`. The hash is the admin user's crypt(3) hash, declared with `neededForUsers = true` so sops-nix provides it before `users.mutableUsers = false` is applied. Never create flat `tailscale/auth-key:` or `users/<username>/hashed-password:` top-level keys.
- The example hosts ship `REPLACE_ME` placeholders for both values. Builds fail if the `users` key is missing from a host's secrets file, because the sops manifest validates it.
- Tailscale auth keys: per-host keys are reusable and non-ephemeral; the GitHub `TS_AUTHKEY` is reusable and ephemeral.
- After changing `.sops.yaml` recipients, run `sops updatekeys`.

## Edit a host secret

```bash
sops hosts/<host>/secrets/secrets.yaml
```

Set the nested `tailscale` `auth-key` value, the `users` `<username>` `hashed-password` value, or both. Verify it decrypts to non-empty values:

```bash
sops -d hosts/<host>/secrets/secrets.yaml
```

## Rotate the admin password hash

1. Generate a new hash with `nix shell nixpkgs#mkpasswd --command mkpasswd -m yescrypt`
   or `openssl passwd -6`.
2. `sops hosts/<host>/secrets/secrets.yaml` and replace the `users` `<username>`
   `hashed-password` value with the quoted hash.
3. Deploy the host so the new secret file and `hashedPasswordFile` are activated.

## Rotate a host Tailscale auth key

The `authKeyFile` value is only used when a node authenticates or re-authenticates. Deploying a new
value does **not** re-authenticate a host that is already on the tailnet.

1. Create a new reusable, non-ephemeral auth key in the Tailscale admin console.
2. `sops hosts/<host>/secrets/secrets.yaml` and replace the `tailscale` `auth-key` value.
3. Verify with `sops -d hosts/<host>/secrets/secrets.yaml`.
4. Deploy the host with `deploy .` or the CI workflow so the new secret file reaches the host.
5. To apply the new key, make the node re-authenticate. Run
   `tailscale logout` on the host, then restart the autoconnect service with
   `systemctl restart tailscaled-autoconnect` so it logs in with the new key, or reinstall the host. Re-check that the node
   has key expiry disabled in the Tailscale admin console; re-authentication can reset it.

## Rotate the CI Tailscale key (TS_AUTHKEY)

1. Create a new reusable, ephemeral auth key.
2. Set it as the GitHub secret:
   ```bash
   gh secret set TS_AUTHKEY --body "tskey-auth-..."
   ```
3. It takes effect on the next workflow run. CI nodes join fresh each run.

## Rotate the deploy key (DEPLOY_SSH_KEY)

deploy-rs with `magicRollback = true` confirms each deploy over a **new** SSH
connection using the key from the SSH agent. In CI, the key is `DEPLOY_SSH_KEY`. If a deploy
replaces the only trusted root key, that confirmation connection is refused and the
deploy is rolled back, so the key must never be swapped in a single step. Rotate in
two phases, trusting both keys in between. `modules/nixos/deploy/default.nix`
trusts `deploy_key.pub` always. It trusts `deploy_key.next.pub` as well **only while that
file exists**. That file must be tracked (the `open-pr` handoff stages it), because flakes only see tracked files.

Phase 1. Trust both keys:

1. Generate the new key beside the old one. Keep `keys/deploy_ed25519` intact for now:
   ```bash
   ssh-keygen -t ed25519 -N "" -C "github-deploy-runner" -f keys/deploy_ed25519.next
   cp keys/deploy_ed25519.next.pub modules/nixos/deploy/deploy_key.next.pub
   ```
2. Run the `open-pr` skill to stage `modules/nixos/deploy/deploy_key.next.pub` and
   open the `develop → master` PR; merge it after CI passes. CI deploys with the **old** key, still
   in `DEPLOY_SSH_KEY`. Hosts now trust both the old and new keys.
3. Switch the GitHub secret to the new private key:
   ```bash
   gh secret set DEPLOY_SSH_KEY < keys/deploy_ed25519.next
   ```
4. Verify that a deploy with the new key succeeds, for example a `workflow_dispatch` run of `deploy`.

Phase 2. Drop the old key:

5. Promote the new key, and remove the `.next` file so only the new key is trusted:
   ```bash
   mv keys/deploy_ed25519.next keys/deploy_ed25519
   mv keys/deploy_ed25519.next.pub keys/deploy_ed25519.pub
   mv -f modules/nixos/deploy/deploy_key.next.pub modules/nixos/deploy/deploy_key.pub
   ```
6. Run the `open-pr` skill to stage the rename and open the `develop → master` PR;
   merge it after CI passes. CI deploys with the new key, which is now the only
   trusted key.

For local deploys, run `ssh-add keys/deploy_ed25519` first. deploy-rs uses the SSH
agent or default identity, so pass the key that is currently trusted.

## Update sops recipients

After editing `.sops.yaml`, for example when adding a host or changing the age key, re-encrypt existing secrets:

```bash
for f in hosts/*/secrets/secrets.yaml; do SOPS_AGE_KEY_FILE="$PWD/keys/age-key.txt" sops updatekeys --yes "$f"; done
```
`sops updatekeys` accepts one file argument, so loop over the files.
