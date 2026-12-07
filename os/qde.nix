{ plasmaPkgs }:
{ config, lib, pkgs, ... }:

let
  qde = import ./kde-x11/session.nix { inherit lib pkgs plasmaPkgs; } {
    id = "qde";
    name = "QDE";
    inherit (import ./qde/packages.nix { inherit (plasmaPkgs) kdePackages; })
      workspace windowManager fileManager;
  };
in
{
  options.services.desktopManager.qde.enable = lib.mkEnableOption "the QDE Plasma desktop session";

  config = lib.mkIf config.services.desktopManager.qde.enable {
    services.displayManager.sessionPackages = [ qde ];
  };
}
