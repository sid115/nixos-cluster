{ config, ... }:

{
  networking = {
    domain = "${config.networking.hostName}.local";
  };
}
