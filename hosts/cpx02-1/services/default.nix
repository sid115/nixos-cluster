{ outputs, ... }:

{
  imports = [
    outputs.nixosModules.harmonia
    outputs.nixosModules.openssh
    outputs.nixosModules.tailscale
  ];
}
