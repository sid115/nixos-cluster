{ outputs, ... }:

{
  nixpkgs.overlays = [
    outputs.overlays.local-packages
    outputs.overlays.modifications
  ];
}
