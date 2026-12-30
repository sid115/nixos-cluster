{ outputs, ... }:

{
  imports = [
    outputs.nixosModules.harmonia
    ./nginx
    outputs.nixosModules.openssh
    outputs.nixosModules.tailscale
  ];
}
