---
name: add-package
description: Use when adding a local package to this repo (pkgs/<package>/ and pkgs/default.nix).
---

# add-package

Add a locally maintained Nix package under `pkgs/<package>/` and expose it through the flake `packages` output and the NixOS overlay.

## Rules

- Leave staging, formatting, flake checks, host builds, commit, push, and PR creation to `open-pr`; do not run git commands here.
- Every package lives at `pkgs/<package>/default.nix`. Any extra files the package needs (patches, scripts, sources, helper `.nix` files) go in that same `pkgs/<package>/` directory. Never put them directly in `pkgs/`.
- `pkgs/<package>/default.nix` must be a function taking its dependencies (`{ lib, stdenv, fetchFromGitHub, ... }:`) so `callPackage` can supply them. Do not reference `pkgs.<attr>` inside it, and do not `import <nixpkgs>`; pass dependencies as arguments.
- Directory name and attr name match: `pkgs/my-package/default.nix` registers as `my-package` (lower-kebab).
- Register the package in `pkgs/default.nix` (`{ pkgs }:`), which is called as `import ./pkgs { inherit pkgs; }` in `flake.nix` and `import ../pkgs { pkgs = final; }` in `overlays/default.nix` (`local-packages` overlay). Do not change that calling convention.
- Whole new packages belong here, not in an overlay file (see `add-overlay`).
- The first build of a new source reports a hash mismatch for `fetchFromGitHub`/`fetchurl`; replace `hash` with the value Nix reports and rebuild.
- `nix flake check` builds `checks.<system>.build-additions`, which links every package in `packages.<system>`; an eval error there means the package or its registration is broken.

## Steps

1. Create the package directory and expression:
   ```
   pkgs/<package>/default.nix
   ```
   ```nix
   {
     lib,
     stdenv,
     fetchFromGitHub,
   }:
   stdenv.mkDerivation (finalAttrs: {
     pname = "my-package";
     version = "1.0.0";

     src = fetchFromGitHub {
       owner = "...";
       repo = "...";
       tag = "v${finalAttrs.version}";
       hash = "sha256-...";
     };

     meta = {
       description = "...";
       license = lib.licenses.mit;
       platforms = lib.platforms.linux;
       mainProgram = "my-package";
     };
   })
   ```
   Put patches, wrapper scripts, and other package-specific files in `pkgs/<package>/` and reference them relatively (`./fix.patch`).
2. Register it in `pkgs/default.nix`:
   ```nix
   { pkgs }:
   {
     my-package = pkgs.callPackage ./my-package { };
   }
   ```
   Pass extra arguments as `pkgs.callPackage ./my-package { someDep = ...; }` when needed.
3. In NixOS configs the package is available as `pkgs.local.my-package`. The `local-packages` overlay exposes `pkgs/default.nix` under the `local` attr, and `modules/nixos/common/overlays.nix` imports it into hosts. Reference it in a module under `modules/nixos/` or in `hosts/<host>/default.nix`, e.g. `environment.systemPackages = [ pkgs.local.my-package ];`.
   Do not reference it as `pkgs.my-package` in host/module code; that attr does not exist.

## Handoff

Run the `open-pr` skill on `develop` to validate the change and open the `develop -> master` PR. After the PR check builds the package, `nix run .#my-package -- --help` is a quick smoke test.
