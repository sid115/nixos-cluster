#!/usr/bin/env bash

# provision host keys, the deploy key, ssh_known_hosts and SOPS/age-encrypted secret skeletons for the nixos-ai-cluster flake.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
cd "$REPO_ROOT"

HOSTS=()
while IFS= read -r host; do
  [[ -f "hosts/${host}/default.nix" ]] || continue
  HOSTS+=("$host")
done < <(find hosts -mindepth 1 -maxdepth 1 -type d -exec basename {} \; 2> /dev/null | LC_ALL=C sort)
if ((${#HOSTS[@]} == 0)); then
  echo "error: no host directories found under hosts/" >&2
  exit 1
fi
DEPLOY_PUB="modules/nixos/deploy/deploy_key.pub"

AGE_KEY="${SOPS_AGE_KEY_FILE:-$REPO_ROOT/keys/age-key.txt}"

missing_tools=()
for tool in ssh-keygen age-keygen ssh-to-age sops; do
  command -v "$tool" > /dev/null 2>&1 || missing_tools+=("$tool")
done
if ((${#missing_tools[@]} > 0)); then
  echo "error: required tools not found: ${missing_tools[*]} (run inside 'nix develop')" >&2
  exit 1
fi

if [[ ! -f "$AGE_KEY" ]]; then
  echo "error: age key not found: $AGE_KEY" >&2
  echo "create one first:" >&2
  echo "  install -d -m 0700 \"$(dirname -- "$AGE_KEY")\"" >&2
  echo "  age-keygen -o \"$AGE_KEY\"" >&2
  exit 1
fi

errors=()

check_key() {
  local priv="$1" pub="$2" derived committed
  if [[ -f "$priv" && -f "$pub" ]]; then
    if ! derived="$(ssh-keygen -y -P "" -f "$priv" < /dev/null 2> /dev/null | awk '{print $1 " " $2}')"; then
      errors+=("$priv could not be read without a passphrase; host/deploy keys must be unencrypted")
      return
    fi
    committed="$(awk '{print $1 " " $2}' "$pub")"
    if [[ "$derived" != "$committed" ]]; then
      errors+=("$priv does not match the committed public key $pub; restore the matching private key, or deliberately remove $pub first")
    fi
  elif [[ -f "$pub" ]]; then
    errors+=("$pub is committed but its private key $priv is missing; restore it from backup, or deliberately remove $pub (and the matching recipient in .sops.yaml) to generate a new key")
  fi
}

for host in "${HOSTS[@]}"; do
  check_key "keys/${host}_ssh_host_ed25519_key" "hosts/${host}/ssh_host_ed25519_key.pub"
done
check_key keys/deploy_ed25519 "$DEPLOY_PUB"

if ((${#errors[@]} > 0)); then
  echo "error: refusing to run; existing key material is inconsistent:" >&2
  for e in "${errors[@]}"; do
    echo "  - $e" >&2
  done
  echo "No files were changed." >&2
  exit 1
fi

USER_AGE="$(age-keygen -y "$AGE_KEY")"

mkdir -p keys
chmod 700 keys

for host in "${HOSTS[@]}"; do
  key="keys/${host}_ssh_host_ed25519_key"
  if [[ ! -f "$key" ]]; then
    ssh-keygen -t ed25519 -N "" -C "${host}-host-key" -f "$key"
  fi
  mkdir -p "hosts/${host}"
  if [[ ! -f "hosts/${host}/ssh_host_ed25519_key.pub" ]]; then
    cp "$key.pub" "hosts/${host}/ssh_host_ed25519_key.pub"
  fi
done

if [[ ! -f keys/deploy_ed25519 ]]; then
  ssh-keygen -t ed25519 -N "" -C "github-deploy-runner" -f keys/deploy_ed25519
fi
mkdir -p modules/nixos/deploy
if [[ ! -f "$DEPLOY_PUB" ]]; then
  cp keys/deploy_ed25519.pub "$DEPLOY_PUB"
fi

tmp_known="$(mktemp ssh_known_hosts.XXXXXX)"
tmp_sops="$(mktemp .sops.yaml.XXXXXX)"
tmp_plain=""
tmp_enc=""
trap 'rm -f "$tmp_known" "$tmp_sops" "${tmp_plain:-}" "${tmp_enc:-}"' EXIT

for host in "${HOSTS[@]}"; do
  printf '%s %s\n' "$host" "$(cat "hosts/${host}/ssh_host_ed25519_key.pub")" >> "$tmp_known"
done

{
  echo "creation_rules:"
  for host in "${HOSTS[@]}"; do
    host_age="$(ssh-to-age -i "hosts/${host}/ssh_host_ed25519_key.pub")"
    host_regex="${host//./\\.}"
    regex="hosts/${host_regex}/secrets/secrets\\.yaml\$"
    printf '  - path_regex: %s\n' "$regex"
    cat <<EOF
    key_groups:
      - age:
          - ${USER_AGE}
          - ${host_age}
EOF
  done
} > "$tmp_sops"

chmod 0644 "$tmp_known" "$tmp_sops"
mv -f "$tmp_known" ssh_known_hosts
mv -f "$tmp_sops" .sops.yaml

for host in "${HOSTS[@]}"; do
  secret="hosts/${host}/secrets/secrets.yaml"
  if [[ ! -f "$secret" ]]; then
    mkdir -p "hosts/${host}/secrets"
    tmp_plain="$(mktemp "hosts/${host}/secrets/.secrets.yaml.plain.XXXXXX")"
    tmp_enc="$(mktemp "hosts/${host}/secrets/.secrets.yaml.enc.XXXXXX")"
    printf 'tailscale:\n  auth-key: "REPLACE_ME"\nusers:\n  USERNAME:\n    hashed-password: "REPLACE_ME"\n' > "$tmp_plain"
    if ! sops --encrypt --input-type yaml --output-type yaml --filename-override "$secret" "$tmp_plain" > "$tmp_enc"; then
      rm -f "$tmp_plain" "$tmp_enc"
      tmp_plain=""
      tmp_enc=""
      echo "error: failed to encrypt $secret; no secret file was created" >&2
      exit 1
    fi
    rm -f "$tmp_plain"
    tmp_plain=""
    chmod 0644 "$tmp_enc"
    mv -f "$tmp_enc" "$secret"
    tmp_enc=""
  fi
done

echo
echo "Bootstrap complete."
echo
echo "Next steps:"
echo "  Fill in the real secrets per host (replace \"REPLACE_ME\"):"
for host in "${HOSTS[@]}"; do
  echo "   sops hosts/${host}/secrets/secrets.yaml"
done
