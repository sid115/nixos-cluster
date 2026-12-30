{
  local-packages = final: prev: { local = import ../pkgs { pkgs = final; }; };

  modifications =
    final: prev:
    let
      files = [
        # ./my-overlay.nix
      ];
      imports = map (f: import f final prev) files;
    in
    builtins.foldl' (a: b: a // b) { } imports;
}
