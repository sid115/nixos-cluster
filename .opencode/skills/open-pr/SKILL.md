---
name: open-pr
description: Use when a change on `develop` is ready to be validated, committed, pushed, and opened as a `develop -> master` pull request for CI checks and deployment.
---

# open-pr

Validate the current change on `develop` and open a pull request to `master`. CI runs `flake` and `build (<host>)` checks; merging to `master` triggers the deploy workflow. This skill owns all shared validation and git work; other skills (for example `add-*`) stop at authoring and hand off here.

## Rules

- Work only on `develop`. Never push to `master` directly.
- Required checks: `flake` and `build (<host>)` (all hosts in directory hosts/).
- Flakes ignore untracked files. Mark every new file with `git add -N` before running `nix flake check` or host builds, or local results and CI will evaluate different trees.
- Never commit `keys/` (gitignored) or plaintext secrets; edit secrets only with `sops` (`hosts/<host>/secrets/secrets.yaml` stays encrypted in git).
- Stage only files that belong to the change; review `git status --short` first.
- Commit message convention: use a scope prefix when it fits (`modules: add <name>`, `overlays: <what was modified>`, `pkgs: add <package>`, `hosts(<host>): <change>`, `flake: <change>`), otherwise describe the change.

## Steps

1. Confirm you are on `develop`, from the repo root inside `nix develop`, and review the working tree:
   ```bash
   git branch --show-current
   git status --short
   ```
2. Mark new files so flakes see them. Skip this if there are no new files:
   ```bash
   git add -N <new files>
   ```
3. Format and fix if needed. This rewrites files where hooks fix them; re-run until it exits 0. It is not a read-only check:
   ```bash
   nix fmt
   ```
4. Run the flake checks:
   ```bash
   nix flake check --keep-going --all-systems
   ```
5. Build the affected hosts:
   ```bash
   nix build .#nixosConfigurations.<host>.config.system.build.toplevel --no-link
   ```
   Build only the hosts the change modifies; build all of them when unsure. A host's sops build fails if its `hosts/<host>/secrets/secrets.yaml` lacks the `users/<username>/hashed-password` key declared by the users module.
6. Commit and push to `develop`:
   ```bash
   git add <changed files>       # never add keys/ (gitignored anyway)
   git commit -m "<scope>: describe your change"
   git push origin develop
   ```
7. Open the pull request:
   ```bash
   gh pr create --base master --head develop --title "..." --body "..."
   ```
8. Verify the CI checks `flake` and `build (<host>)` pass on the PR before merging.
