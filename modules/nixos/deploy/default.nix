{ lib, ... }:

{
  # deploy_key.next.pub only exists during a deploy-key rotation. While it exists both keys are trusted.
  users.users.root.openssh.authorizedKeys.keyFiles = [
    ./deploy_key.pub
  ]
  ++ lib.optional (builtins.pathExists ./deploy_key.next.pub) ./deploy_key.next.pub;

  services.openssh.settings.PermitRootLogin = lib.mkForce "prohibit-password";
}
