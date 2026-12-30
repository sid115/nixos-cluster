{ config, lib, ... }:

let
  user = "sid";
in
{
  users = {
    groups.${user} = { };

    users.${user} = {
      isNormalUser = true;
      group = user;
      extraGroups = [ "wheel" ];
      hashedPasswordFile = config.sops.secrets."users/${user}/hashed-password".path;
      openssh.authorizedKeys.keyFiles = map (f: ./pubkeys/${f}) (
        builtins.filter (n: lib.hasSuffix ".pub" n && n != "placeholder.pub") (builtins.attrNames (builtins.readDir ./pubkeys))
      );
    };
  };

  sops.secrets."users/${user}/hashed-password" = {
    neededForUsers = true;
    owner = "root";
    group = "root";
    mode = "0400";
  };
}
