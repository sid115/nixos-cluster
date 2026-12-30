{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs/v1.0.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    git-hooks = {
      url = "github:cachix/git-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      sops-nix,
      deploy-rs,
      disko,
      git-hooks,
      ...
    }@inputs:
    let
      inherit (self) outputs;

      systems = [ "x86_64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      mkNixosConfiguration =
        system: modules:
        nixpkgs.lib.nixosSystem {
          inherit modules system;
          specialArgs = { inherit inputs outputs; };
        };

      mkNode =
        name:
        let
          host = self.nixosConfigurations.${name};
        in
        {
          hostname = name;
          profiles.system.path = deploy-rs.lib.${host.pkgs.stdenv.hostPlatform.system}.activate.nixos host;
        };
    in
    {
      packages = forAllSystems (pkgs: import ./pkgs { inherit pkgs; });

      overlays = import ./overlays;

      nixosModules = import ./modules/nixos;

      nixosConfigurations = {
        cpx02-0 = mkNixosConfiguration "x86_64-linux" [ ./hosts/cpx02-0 ];
        cpx02-1 = mkNixosConfiguration "x86_64-linux" [ ./hosts/cpx02-1 ];
      };

      deploy = {
        sshUser = "root";
        remoteBuild = false;
        magicRollback = true;
        sshOpts = [
          "-o"
          "StrictHostKeyChecking=yes"
          "-o"
          "UserKnownHostsFile=${./ssh_known_hosts}"
        ];
        nodes = nixpkgs.lib.genAttrs (builtins.attrNames self.nixosConfigurations) mkNode;
      };

      checks = forAllSystems (
        pkgs:
        let
          inherit (pkgs.stdenv.hostPlatform) system;
        in
        deploy-rs.lib.${system}.deployChecks self.deploy
        // {
          pre-commit-check = git-hooks.lib.${system}.run {
            src = ./.;
            hooks = {
              nixfmt = {
                enable = true;
                settings.width = 120;
              };
              shellcheck.enable = true;
              statix.enable = true;
              yamllint = {
                enable = true;
                excludes = [ "secrets.yaml" ];
                settings.configData = "{rules: {line-length: {max: 120}}}";
              };
            };
          };

          build-additions = pkgs.linkFarm "added-packages-${system}" self.packages.${system};

          build-modifications = pkgs.linkFarm "modified-packages-${system}" (
            pkgs.lib.filterAttrs (_: v: pkgs.lib.isDerivation v) (self.overlays.modifications pkgs pkgs)
          );
        }
      );

      formatter = forAllSystems (
        pkgs:
        let
          inherit (pkgs.stdenv.hostPlatform) system;
          inherit (self.checks.${system}.pre-commit-check.config) package configFile;
        in
        pkgs.writeShellScriptBin "pre-commit-run" "${pkgs.lib.getExe package} run --all-files --config ${configFile}"
      );

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.actionlint
            pkgs.age
            pkgs.curl
            pkgs.deadnix
            pkgs.deploy-rs
            pkgs.disko
            pkgs.gh
            pkgs.git
            pkgs.jq
            pkgs.mkpasswd
            pkgs.nixfmt
            pkgs.nixos-anywhere
            pkgs.openssh
            pkgs.pre-commit
            pkgs.shellcheck
            pkgs.sops
            pkgs.ssh-to-age
            pkgs.statix
            pkgs.tailscale
            pkgs.yq-go
          ];
        };
      });
    };
}
