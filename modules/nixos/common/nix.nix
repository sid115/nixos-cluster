{
  nix = {
    # use flakes
    channel.enable = false;

    # de-duplicate store paths using hardlinks
    optimise.automatic = true;

    # garbage collection
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };

    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];

      # avoid disk full issues
      max-free = 3000 * 1024 * 1024;
      min-free = 512 * 1024 * 1024;

      # avoid copying unnecessary stuff over SSH
      builders-use-substitutes = true;

      download-buffer-size = 524288000; # 500 MiB

      # add all wheel users to the trusted-users group
      trusted-users = [
        "@wheel"
        "root"
      ];

      # binary caches
      substituters = [
        "https://cache.nixos.org"
        "https://nix-community.cachix.org"
        "https://numtide.cachix.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        "numtide.cachix.org-1:2ps1kLBUWjxIneOy1Ik6cQjb41X0iXVXeHigGmycPPE="
      ];
    };
  };
}
