# Installing a host

How to install a host from this flake onto a fresh server.
The name `cpx02-0` is an example. Rename hosts to your own.

## Prerequisites

- Completed [`docs/bootstrap.md`](bootstrap.md) successfully.
- A server booted into the [NixOS minimal ISO](https://nixos.org/download/), reachable over the network with root SSH access. Set a root password on the ISO console (`passwd`) or add your workstation key there.
- Entered the devshell (`nix develop` / direnv).

Repeat the steps below for every host in this flake.

## 1. Prepare the host SSH key overlay

sops-nix decrypts on first boot with `/etc/ssh/ssh_host_ed25519_key`, so the key must be in the new root before the system starts.
Build a tree for `nixos-anywhere --extra-files`:

```bash
extra="$(mktemp -d)"
install -d -m 0755 "$extra/etc/ssh"
install -m 0600 keys/cpx02-0_ssh_host_ed25519_key "$extra/etc/ssh/ssh_host_ed25519_key"
install -m 0644 keys/cpx02-0_ssh_host_ed25519_key.pub "$extra/etc/ssh/ssh_host_ed25519_key.pub"
```

## 2. Run nixos-anywhere

```bash
SSHPASS='<root-password>' nixos-anywhere --env-password \
  --flake .#cpx02-0 \
  --target-host root@<ip> \
  --extra-files "$extra"
```

Optional dry run in a local VM before installing on the real server:

```bash
nixos-anywhere --flake .#cpx02-0 --vm-test
```

On low-RAM targets (< 2 GiB), disable destination substitution and skip the disko dependency upload:

```bash
SSHPASS='<root-password>' nixos-anywhere --env-password \
  --flake .#cpx02-0 \
  --target-host root@<ip> \
  --extra-files "$extra" \
  --no-substitute-on-destination \
  --no-disko-deps
```

## 3. Verify SSH access

- Verify SSH to `<admin-user>@<ip>` on port 22 works without Tailscale (key-only, password auth off). Recovery: `ssh -i keys/deploy_ed25519 root@<ip>`.
- Verify SSH to `<admin-user>@<host>` over the tailnet on port 22 works (key-only; the hosts use plain OpenSSH, not Tailscale SSH).

## 4. After install

Do this only after you have installed and verified every host installation:

In the Tailscale admin console:

- Disable key expiry on each host once it has joined: In Machines, open the `...`-menu and choose Disable key expiry.
- The CI node (tagged by its ephemeral auth key) must be allowed to reach each host on TCP port 22.

You can now deploy changes after merging them to master in the GitHub web UI.
