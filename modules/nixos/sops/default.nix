{
  inputs,
  config,
  ...
}:

let
  sopsFile = inputs.self.outPath + "/hosts/${config.networking.hostName}/secrets/secrets.yaml";
in
{
  imports = [ inputs.sops-nix.nixosModules.sops ];

  sops = {
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

    # Fail evaluation (instead of silently decrypting nothing) when the host
    # name has no secrets file, e.g. after renaming the example hosts.
    defaultSopsFile =
      if builtins.pathExists sopsFile then
        sopsFile
      else
        throw "sops: host '${config.networking.hostName}' has no secrets file at ${toString sopsFile} (fix networking.hostName, run scripts/bootstrap-secrets.sh, or git add the secrets file — untracked files are invisible to the flake)";
  };
}
