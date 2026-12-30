---
name: add-overlay
description: Use when adding a package override or modification to this repo (overlays/<name>.nix and overlays/default.nix).
---

# add-overlay

Add one package modification as a standalone overlay file in `overlays/` and register it in the cluster's overlay set.

## Rules

- Leave staging, formatting, flake checks, host builds, commit, push, and PR creation to `open-pr`; do not run git commands here.
- One override per file: `overlays/<name>.nix`, with the two-argument overlay signature `final: prev:`, not legacy `self: super:`.
- Register the file in the `files` list of the `modifications` overlay in `overlays/default.nix` (`./<name>.nix`). Nix never applies an overlay file that is not listed there.
- Use `prev` for the package you are modifying, the package set before this overlay, and `final` for dependencies so overrides see each other. Never reference the attribute you are defining via `final` unless you are sure it is a different attribute. `final.<same-attr>` recurses infinitely.
- Whole new packages go in `pkgs/<package>/default.nix`, not here (see `add-package`). Overlays only modify/override existing packages.
- Overlay files are imported as `import f final prev`, so they must be a function of exactly `final: prev:`.
- No `import <nixpkgs>`; use `prev.<pkg>`/`final.<pkg>` and `prev.callPackage` for local files (relative `import ../pkgs` paths inside the flake are fine and pure).
- Wiring is in `modules/nixos/common/overlays.nix`: it applies `outputs.overlays.local-packages` and `outputs.overlays.modifications` through `nixpkgs.overlays`. If you add a new top-level overlay attr to `overlays/default.nix` (rather than a file in the `modifications` list), also add it there.
- `build-modifications` evaluates the overlay against un-overlaid `pkgs` (`final = prev`), so it catches syntax and benign attribute errors; only an affected host build proves the real fixpoint applies cleanly.

## Steps

1. Create `overlays/<name>.nix`:
   ```nix
   final: prev: {
     my-package = prev.my-package.overrideAttrs (old: {
       patches = (old.patches or [ ]) ++ [ ./my-package.patch ];
     });
   }
   ```
   Keep files the overlay needs (patches, scripts) next to it in `overlays/`, or put package-level material under the package's `pkgs/<package>/` directory.
   Common forms:
   ```nix
   # version bump / source override
   final: prev: {
     my-package = prev.my-package.overrideAttrs (old: {
       version = "1.2.3";
       src = prev.fetchFromGitHub { /* ... */ };
     });
   }
   ```
   ```nix
   # swap the implementation of an existing package name
   final: prev: {
     my-package = final.callPackage ../pkgs/my-package { };
   }
   ```
2. Add the new file to the `files` list in `overlays/default.nix`:
   ```nix
   files = [
     ./<name>.nix
   ];
   ```
3. Confirm the modified package is actually used where intended, for example `pkgs.<name>` in a host or module resolves to the overlaid attr. If the host does not reference the attribute, the overlay has no effect.

## Handoff

Run the `open-pr` skill on `develop` to validate the change and open the `develop -> master` PR.
