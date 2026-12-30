---
name: add-module
description: Use when adding a shared NixOS module to this repo (modules/nixos/<name>/ and its outputs.nixosModules registration).
---

# add-module

Add a reusable NixOS module under `modules/nixos/<name>/` and expose it as a flake `nixosModules` output that hosts opt into.

## Rules

- Leave staging, formatting, flake checks, host builds, commit, push, and PR creation to `open-pr`; do not run git commands here.
- One module per directory: `modules/nixos/<name>/default.nix`, lower-kebab `<name>` matching the attr name. Any files the module needs (scripts, helper `.nix` files, static assets) go inside that same directory. Never put them directly in `modules/nixos/`.
- Register it in `modules/nixos/default.nix` (`<name> = import ./<name>;`). `flake.nix` exposes that file as `nixosModules = import ./modules/nixos;`, so this is what creates `outputs.nixosModules.<name>`. An unregistered directory is invisible to hosts and evaluation.
- A module is a plain NixOS module function. Take only the arguments you use plus `...`: `{ config, lib, pkgs, ... }:` for nixpkgs modules; add `inputs` and/or `outputs` when you need a flake input (`inputs.sops-nix.nixosModules.sops`) or this flake's own outputs (`outputs.overlays.local-packages`). `mkNixosConfiguration` supplies both via `specialArgs`.
- Keep shared modules host-agnostic: derive host-specific values from `config`, for example `config.networking.hostName`, never hardcode a host name or a `hosts/` path. Host-only settings belong in `hosts/<host>/`.
- Registering a module does nothing by itself. Hosts opt in by adding `outputs.nixosModules.<name>` to `imports` in `hosts/<host>/default.nix`. A module no host imports is only parsed as a value until something imports it; the affected host build proves evaluation.
- Make configurable modules option-driven: declare `options.<namespace>.<feature>.enable = lib.mkEnableOption "...";` and guard the configuration with `lib.mkIf cfg.enable`. A module that is simply on when imported (like `openssh`, `sops`, `tailscale`) can set config directly. No shared module defines options yet, so pick a namespace prefix of your own.
- `modules/nixos/common/` is the always-on baseline set: submodules there are plain files (`modules/nixos/common/<name>.nix`) imported from `modules/nixos/common/default.nix`. Tweaks that every host should always get go there, not in a new top-level module.
- A module may import third-party module sets (`imports = [ inputs.sops-nix.nixosModules.sops ];`); avoid importing the same module twice if an existing module such as `sops` already does. Never import files from `hosts/` in a shared module.
- Modules configure NixOS; they are not package sets. New packages go under `pkgs/<package>/` (see `add-package`), package overrides under `overlays/<name>.nix` (see `add-overlay`), and new hosts under `hosts/<host>/` (see `add-host`).
- Secrets stay in sops: reference them through `sops.secrets."<section>/<key>"` and keep the encrypted YAML in `hosts/<host>/secrets/secrets.yaml`; never inline plaintext or new key material in a module.

## Steps

1. Create `modules/nixos/<name>/default.nix`:
   ```nix
   { config, lib, pkgs, ... }:

   {
     # NixOS configuration, e.g.
     # environment.systemPackages = [ pkgs.<something> ];
   }
   ```
   Option-gated variant:
   ```nix
   { config, lib, ... }:

   let
     cfg = config.<namespace>.<feature>;
   in
   {
     options.<namespace>.<feature>.enable = lib.mkEnableOption "<feature>";

     config = lib.mkIf cfg.enable {
       # ...
     };
   }
   ```
   Flake-input / flake-output variant:
   ```nix
   { inputs, outputs, ... }:

   {
     imports = [ inputs.sops-nix.nixosModules.sops ];
     nixpkgs.overlays = [ outputs.overlays.local-packages ];
   }
   ```
2. Register it in `modules/nixos/default.nix`:
   ```nix
   {
     common = import ./common;
     # ...
     <name> = import ./<name>;
   }
   ```
3. Import it from each host that should use it, in `hosts/<host>/default.nix`:
   ```nix
   imports = [
     # ...
     outputs.nixosModules.<name>
   ];
   ```

## Handoff

Run the `open-pr` skill on `develop` to validate the change and open the `develop -> master` PR.
