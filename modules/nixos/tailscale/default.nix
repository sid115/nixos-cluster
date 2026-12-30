{ config, ... }:

let
  cfg = config.services.tailscale;
in
{
  sops.secrets."tailscale/auth-key" = { };

  services.tailscale = {
    enable = true;
    authKeyFile = config.sops.secrets."tailscale/auth-key".path;
    extraSetFlags = [
      "--accept-dns=true"
    ];
  };

  systemd.services.tailscaled-autoconnect.after = [ "sops-nix.service" ];

  networking.firewall.trustedInterfaces = [ cfg.interfaceName ];
}
