{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    curl
    dig
    dnsutils
    htop
    iproute2
    jq
    lm_sensors
    netcat-openbsd
    openssl
    p7zip
    pciutils
    psmisc
    rclone
    ripgrep
    rsync
    tcpdump
    unzip
    usbutils
    wget
    yq
    zip
  ];
}
