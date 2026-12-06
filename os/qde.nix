{ plasmaPkgs }:
{ config, lib, pkgs, ... }:

let
  qde = import ./kde-x11/session.nix { inherit lib pkgs plasmaPkgs; } {
    id = "qde";
    name = "QDE";
    workspace = import ./qde-plasma.nix { inherit plasmaPkgs; };
  };
in
{
  options.services.desktopManager.qde.enable = lib.mkEnableOption "the QDE Plasma desktop session";

  config = lib.mkIf config.services.desktopManager.qde.enable {
    services.displayManager.sessionPackages = [ qde ];
  };
}
