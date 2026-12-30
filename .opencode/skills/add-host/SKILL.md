---
name: add-host
description: Use when adding a new NixOS host to this repo (hosts/<host>/, flake.nix nixosConfigurations, bootstrap key and sops secret, CI/deploy workflows).
---

# add-host

Add a new NixOS host `<host>` to the cluster. Replace `<host>` with a hostname the human provides.

## Rules

- Leave staging, formatting, flake checks, host builds, commit, push, and PR creation to `open-pr`; do not run git commands here.
- Only public material belongs in git: `flake.nix`, `hosts/<host>/`, `.sops.yaml`, `ssh_known_hosts`, `.github/workflows/`, and docs. Private keys stay under `keys/` (gitignored).
- `hosts/<host>/hardware.nix` must be the real, committed hardware config and must not define `fileSystems`. Never pass `--generate-hardware-config` to `nixos-anywhere`.
- `nixos-anywhere` wipes the target disk; verify the target IP and disk device (`lsblk`) first.
- Replace the `USERNAME` admin placeholder and fill the sops secrets before installing; builds fail if `users/<username>/hashed-password` is missing.

## Steps

1. Create `hosts/<host>/` by mirroring an existing host:
   - `default.nix` imports `./boot.nix`, `./hardware.nix`, and `./disko.nix` via relative paths plus the shared modules via `outputs`: `outputs.nixosModules.common`, `.deploy`, `.openssh`, `.sops`, `.tailscale`, `.users.USERNAME` (use `.users.<username>` if the admin user was already renamed). It sets `networking.hostName = "<host>"` and `system.stateVersion = "26.11"`. The sops module derives `sops.defaultSopsFile` from `networking.hostName` and fails evaluation if `hosts/<host>/secrets/secrets.yaml` is missing/untracked, so no per-host sops file option is needed.
   - `boot.nix` sets GRUB hybrid boot (`efiSupport` + `efiInstallAsRemovable`); disko adds `boot.loader.grub.devices` from the EF02 partition.
   - `disko.nix` sets the disk layout and `fileSystems` (GPT: 1M EF02, 512M EF00 `/boot`, ext4 `/`). Set `disko.devices.disk.main.device` (default `/dev/sda`; verify with `lsblk` on the target).
   - `hardware.nix` is the real hardware config (copy an existing host's, or `nixos-generate-config --show-hardware-config --no-filesystems` on the target); it must **not** define `fileSystems`. For Hetzner Cloud keep the `(modulesPath + "/profiles/qemu-guest.nix")` import. Never pass `--generate-hardware-config` to `nixos-anywhere`.
2. Register the host in `flake.nix` under `nixosConfigurations`:
   ```nix
   <host> = mkNixosConfiguration "x86_64-linux" [ ./hosts/<host> ];
   ```
   `mkNixosConfiguration` only sets `system` and `specialArgs = { inherit inputs outputs; }`; the NixOS modules come from the host imports (`modules/nixos/sops` imports `inputs.sops-nix.nixosModules.sops`, `hosts/<host>/disko.nix` imports `inputs.disko.nixosModules.disko`). `deploy.nodes` is auto-generated from `builtins.attrNames self.nixosConfigurations` via `mkNode`, so no `deploy.nodes` edit is needed.
3. Run the bootstrap script. It is idempotent and derives hosts from `hosts/*/`, so no script edit is needed:
   ```bash
   bash scripts/bootstrap-secrets.sh
   ```
   This generates `keys/<host>_ssh_host_ed25519_key` (comment `<host>-host-key`), copies the pubkey to `hosts/<host>/ssh_host_ed25519_key.pub`, regenerates `.sops.yaml` (per-host rule with the cluster age key plus the host's age recipient derived via `ssh-to-age`), regenerates `ssh_known_hosts` in `host <pubkey>` format, and creates an encrypted `hosts/<host>/secrets/secrets.yaml` skeleton when absent. The skeleton has placeholders for the `tailscale` `auth-key` and the `users` `USERNAME` `hashed-password` values. The cluster age key is `keys/age-key.txt` (`SOPS_AGE_KEY_FILE`; exported by direnv).
4. Fill in the host secrets:
   ```bash
   sops hosts/<host>/secrets/secrets.yaml
   ```
   Edit the nested `tailscale` `auth-key` value (reusable, non-ephemeral; replace `REPLACE_ME`) and the `users` `<username>` `hashed-password` value (generate the hash with `nix shell nixpkgs#mkpasswd --command mkpasswd -m yescrypt` or `openssl passwd -6`, quote it). Verify it decrypts with `sops -d hosts/<host>/secrets/secrets.yaml`.
   If you changed `.sops.yaml` by hand instead of re-running bootstrap, re-encrypt existing secrets:
   ```bash
   for f in hosts/*/secrets/secrets.yaml; do SOPS_AGE_KEY_FILE="$PWD/keys/age-key.txt" sops updatekeys --yes "$f"; done
   ```
5. Add `<host>` to CI and deploy workflows:
   - Append `<host>` to the `build` job's `matrix.host` list in `.github/workflows/ci.yml`.
   - Add `tailscale ping -c 1 <host>` alongside the other hosts in `.github/workflows/deploy.yml`.
6. Update docs that enumerate example hosts if applicable: `README.md`, `docs/bootstrap.md`, `docs/install.md`, `AGENTS.md`.

## Handoff

Run the `open-pr` skill on `develop` to validate the change and open the `develop -> master` PR. Once its build check passes and before merging, install the host with disko and `nixos-anywhere` following `docs/install.md` (copies the pre-generated host SSH key via `--extra-files`; wipes the target disk). Never pass `--generate-hardware-config`.
