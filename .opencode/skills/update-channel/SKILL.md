---
name: update-channel
description: Use when bumping the NixOS release/channel (nixpkgs branch) in this repo, e.g. nixos-26.11 to a future release.
---

# update-channel

Move the cluster to a new NixOS channel/release. The nixpkgs input is pinned to a release branch in `flake.nix`, and `flake.lock` records the exact rev.

## Rules

- Leave staging, formatting, flake checks, host builds, commit, push, and PR creation to `open-pr`; do not run git commands here.
- Do not bump `system.stateVersion` without cause. It lives in each `hosts/*/default.nix`, currently `"26.11"`, and must stay at the release the host was installed or first configured on unless the NixOS release notes require a change.
- Only touch channel references. Leave unrelated docs and skills alone.

## Steps

1. Edit the nixpkgs input branch in `flake.nix`:
   ```nix
   nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
   ```
   Change the ref to the target release, for example `nixos-27.05`. Other inputs follow `nixpkgs`.
2. Lock the latest rev of that branch from inside the dev shell:
   ```bash
   nix develop
   nix flake update nixpkgs
   ```
   Confirm `flake.lock` has `"ref": "<target>"` and a new `rev`/`lastModified` for `nixpkgs`. If nothing changed, the lock was already current.
3. Check `system.stateVersion` in every `hosts/*/default.nix` and the NixOS release notes. Bump it only when required; otherwise leave it as-is.
4. Search for stale channel strings and update obvious ones:
   ```bash
   grep -rnE 'nixos-unstable|nixos-[0-9]+\.[0-9]+' --exclude-dir=.git --exclude-dir=keys .
   ```

## Handoff

Run the `open-pr` skill on `develop` to validate the change and open the `develop -> master` PR.
