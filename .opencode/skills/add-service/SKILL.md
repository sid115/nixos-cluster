---
name: add-service
description: Use when adding a host-specific NixOS service to this repo (hosts/<host>/services/<service>/).
---

# add-service

Add a host-specific NixOS configuration block as a service under `hosts/<host>/services/<service>/` and import it from that host's `services` module.

## Rules

- Leave staging, formatting, flake checks, host builds, commit, push, and PR creation to `open-pr`; do not run git commands here.
- Every service lives at `hosts/<host>/services/<service>/default.nix`. Any extra files the service needs (scripts, helper `.nix` files, static assets, tmpfiles snippets) go inside that same directory. Never put them directly in `hosts/<host>/services/`.
- Directory name and service name match: lower-kebab `hosts/<host>/services/<service>/` (e.g. `forgejo`, `prometheus`, `backup`).
- A service is a plain NixOS module function. Take only the arguments you use plus `...`: `{ config, lib, pkgs, ... }:`. Add `inputs` and/or `outputs` when you need a flake input or this flake's outputs (`outputs.nixosModules.<name>`, `outputs.overlays.local-packages`); `mkNixosConfiguration` supplies both via `specialArgs`.
- Register the service in `hosts/<host>/services/default.nix` as a relative import:
  ```nix
  imports = [
    ./<service>
    outputs.nixosModules.openssh
    outputs.nixosModules.tailscale
  ];
  ```
  An unregistered directory is invisible to evaluation.
- `hosts/<host>/default.nix` must import `./services` (both example hosts already do). If a host is missing that line, add it:
  ```nix
  imports = [
    ./boot.nix
    ./hardware.nix
    ./disko.nix

    ./services
  ];
  ```
- Services are host-specific. If more than one host needs the same configuration, extract it to `modules/nixos/<name>/` instead (see `add-module`); do not copy the service directory across hosts.
- Do not repeat host-wide settings owned by `hosts/<host>/default.nix` (hostname, stateVersion, sops, users, common). Put only the service's own configuration here.
- Secrets stay in sops: reference them through `sops.secrets."<section>/<key>"` and keep the encrypted YAML in `hosts/<host>/secrets/secrets.yaml`; never inline plaintext or new key material in a service.
- Local packages are referenced as `pkgs.local.<package>` (see `add-package`), never `pkgs.<package>`.
- Use `pkgs.local.<package>` / flake inputs rather than loose downloads; keep the service reproducible and declarative.
- The affected host build run by `open-pr` proves the service evaluates; an eval error usually means a missing import, a typo in an option path, or an undefined argument.

## Steps

1. Create the service directory and module:
   ```
   hosts/<host>/services/<service>/default.nix
   ```
   ```nix
   { config, pkgs, ... }:

   {
     # NixOS configuration for this service, e.g.
     services.<name>.enable = true;
     services.<name>.settings = {
       # ...
     };
   }
   ```
   Flake-input / flake-output variant:
   ```nix
   { inputs, outputs, ... }:

   {
     imports = [ outputs.nixosModules.<name> ];
     nixpkgs.overlays = [ outputs.overlays.local-packages ];
   }
   ```
   Put scripts, helper `.nix` files, and other service-specific files in `hosts/<host>/services/<service>/` and reference them relatively (`./script.sh`).
2. Import it from the host's services module, `hosts/<host>/services/default.nix`:
   ```nix
   {
     outputs,
     ...
   }:

   {
     imports = [
       ./<service>
       outputs.nixosModules.openssh
       outputs.nixosModules.tailscale
     ];
   }
   ```

## Handoff

Run the `open-pr` skill on `develop` to validate the change and open the `develop -> master` PR.
