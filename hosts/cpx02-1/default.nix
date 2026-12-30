{ outputs, ... }:

{
  imports = [
    ./boot.nix
    ./hardware.nix
    ./disko.nix

    ./services

    outputs.nixosModules.common
    outputs.nixosModules.deploy
    outputs.nixosModules.sops
    outputs.nixosModules.users.sid
  ];

  networking.hostName = "cpx02-1";
  system.stateVersion = "26.11";
}
