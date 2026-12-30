# Bootstrap

One-time setup for this cluster: cluster age key, host/deploy keys, sops recipients, secrets, GitHub repo + Actions, and preparing a host for install.

## Prerequisites

- A machine with Nix (flakes enabled) and the devshell tools available.
- Tailscale admin access (to create auth keys).
- A GitHub account (to create the repo, set secrets, and configure branch protection).

## 1. Rename the example hosts

Host names come from the directories under `hosts/`, so pick your host names and update:

- `hosts/<host>/` directory names
- `networking.hostName` in each `hosts/<host>/default.nix`
- the `nixosConfigurations` entries in `flake.nix`
- hostnames in `.github/workflows/ci.yml` and `.github/workflows/deploy.yml`

Then adjust per-host config as needed:

- `device` in each `hosts/<host>/disko.nix` (verify with `lsblk` on the target)
- `hosts/<host>/boot.nix`
- `hosts/<host>/hardware.nix`: Generate it on the host with `nixos-generate-config --show-hardware-config --no-filesystems`.

## 2. Remove the example key material and create the cluster age key

The repo ships with generated example keys for the example hosts.
After renaming the hosts, remove the example public halves (`hosts/*/ssh_host_ed25519_key.pub`, `hosts/*/secrets/secrets.yaml`, `modules/nixos/deploy/deploy_key.pub`) and the matching example private keys under `keys/`.

The cluster age key lives at repo root `keys/age-key.txt` (gitignored).
Create it if you do not have it:

```bash
install -d -m 0700 keys
age-keygen -o keys/age-key.txt
```

With direnv, `.envrc` exports `SOPS_AGE_KEY_FILE` to this path.
Without direnv, export it explicitly or rely on the default:
`SOPS_AGE_KEY_FILE="$PWD/keys/age-key.txt"`.

## 3. Enter the devshell and run the bootstrap script

```bash
nix develop   # or `direnv allow`
bash scripts/bootstrap-secrets.sh
```

The script generates for every `hosts/<host>/` directory:

- host SSH keys `keys/<host>_ssh_host_ed25519_key` (+ pubkey committed under `hosts/<host>/ssh_host_ed25519_key.pub`)
- the deploy key `keys/deploy_ed25519` (+ pubkey committed under `modules/nixos/deploy/deploy_key.pub`)
- `ssh_known_hosts`
- `.sops.yaml` (age recipients: the cluster age key plus each host's own SSH host key)
- encrypted secret skeletons `hosts/<host>/secrets/secrets.yaml`

Private keys stay under `keys/` (gitignored).

## 4. Fill in the host secrets

Create one reusable, non-ephemeral Tailscale auth key per host, and generate a password hash for your admin user:

```bash
mkpasswd -m yescrypt
```

Then edit each host secret (inside direnv, or with `SOPS_AGE_KEY_FILE` exported):

```bash
sops hosts/<host>/secrets/secrets.yaml
```

Set the `auth-key` value under `tailscale` (replace `REPLACE_ME`) and the `hashed-password` value under `users/<yourname>` (replace `USERNAME` with your admin username and `REPLACE_ME` with the hash):

```yaml
tailscale:
  auth-key: "tskey-auth-..."
users:
  <yourname>:
    hashed-password: "$y$j9T$..."
```

Verify each secret decrypts to non-empty values:

```bash
sops -d hosts/<host>/secrets/secrets.yaml
```

## 5. Replace the admin placeholder

The repo uses the placeholder `USERNAME`.
Replace it with your username:

- Rename `modules/nixos/users/USERNAME/` to `modules/nixos/users/<yourname>/`.
- In `modules/nixos/users/<yourname>/default.nix`, set the `user` binding to `"<yourname>"`.
- In `modules/nixos/users/default.nix`, rename the `USERNAME` attribute to `<yourname>` (`USERNAME = import ./USERNAME;`).
- In every `hosts/<host>/default.nix`, replace the import `outputs.nixosModules.users.USERNAME` with `outputs.nixosModules.users.<yourname>`.
- Put your real SSH public keys in `modules/nixos/users/<yourname>/pubkeys/*.pub` and delete `placeholder.pub`. Every `*.pub` in that directory except `placeholder.pub` is authorized.
- Set the account password hash in each host's sops secret under `users`, then `<yourname>`, then `hashed-password`.

## 6. Check the host configurations

```bash
nix flake check --no-build

# For every host:
nix build .#nixosConfigurations.<host>.config.system.build.toplevel --no-link
```

## 7. Commit the public material

```bash
git init
git add -A
git commit -m "initial commit"
```

Also commit your changes under `modules/nixos/users/` (user module, pubkeys), `hosts/`, and `flake.nix`.
Flakes ignore untracked files, so a new pubkey or secrets file only becomes visible after `git add`.

Never commit `keys/` (gitignored).

## 8. Create the GitHub repo, set secrets, and push

- Create the repository on GitHub
- Add remote repository as "origin"
- Set the secrets:

```bash
gh secret set DEPLOY_SSH_KEY < keys/deploy_ed25519
gh secret set TS_AUTHKEY --body "tskey-auth-..."   # reusable + ephemeral
```

- Push to branches `develop` and `master`:

```bash
git push origin master
git checkout -b develop
git push -u origin develop
```

The deploy workflow will fail which is expected.

## 9. Protect `master` and configure Tailscale

In the repository's branch protection settings, require the CI checks (`flake` and the per-host build jobs) before merging into `master`.
Merging to `master` triggers the deploy workflow.

In the Tailscale admin console:

- **Disable key expiry** on each host once it has joined: In Machines, open the menu and choose Disable key expiry.
- **ACLs:** the CI node (tagged by its ephemeral auth key) must be allowed to reach each host on TCP port 22 (deploy/SSH) and TCP port 5000 (Harmonia binary cache, `http://<host>:5000`).
