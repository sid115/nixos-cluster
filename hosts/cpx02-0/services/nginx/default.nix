{ pkgs, ... }:

{
  services.nginx = {
    enable = true;

    # Serve the stock nginx "Welcome to nginx!" page.
    virtualHosts."_" = {
      default = true;
      root = "${pkgs.nginx}/html";
    };
  };

  # Tailnet-only: port 80 is intentionally not opened on the public interface;
  # the tailscale module already trusts the tailnet interface.
}
