# nixos-cluster

A small NixOS flake for a cluster of servers: per-host NixOS configurations, sops-nix encrypted secrets, disko disk layouts, deploy-rs deployments, and CI that builds and deploys every host.

## Bootstrap keys and secrets

Before use, rename the example hosts (`cpx02-0`, `cpx02-1`), replace the `USERNAME` admin placeholder, and regenerate the example key material.
These required edits are documented in [`docs/bootstrap.md`](docs/bootstrap.md) alongside the full one-time setup.

## Install hosts

Installing a host uses disko + `nixos-anywhere`, which **wipes the target disk**.
Follow [`docs/install.md`](docs/install.md).

## Updating recipients

If you change `.sops.yaml`, re-encrypt the existing secrets with `sops updatekeys`:

```bash
for f in hosts/*/secrets/secrets.yaml; do SOPS_AGE_KEY_FILE="$PWD/keys/age-key.txt" sops updatekeys --yes "$f"; done
```

## Deploy

- CI (recommended): work on `develop` and open a `develop -> master` PR. Merging to `master` triggers the deploy workflow.
- Manual deploy from the workstation: `deploy .`.
