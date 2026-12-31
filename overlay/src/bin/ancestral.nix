pkgs:
let
  pin = builtins.fromJSON (builtins.readFile ./ancestral.json);
  source = builtins.fetchGit {
    url = "https://github.com/new-human-shell/ancestral.git";
    ref = "master";
    inherit (pin) rev;
  };
in pkgs.callPackage "${source}/desktop/linux/package.nix" { }
