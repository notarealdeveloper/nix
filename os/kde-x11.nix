{ plasmaPkgs }:
{ lib, pkgs, ... }:

{
  services.displayManager.sessionPackages = [
    (import ./kde-x11/session.nix { inherit lib pkgs plasmaPkgs; } {
      id = "kde";
      name = "KDE";
      workspace = plasmaPkgs.kdePackages.plasma-workspace;
    })
  ];

  # Used by the Plasma screen locker in both X11 sessions.
  security.pam.services.kde = {
    fprintAuth = false;
    p11Auth = false;
  };

  services.upower.enable = true;
  services.power-profiles-daemon.enable = lib.mkDefault true;
  services.fwupd.enable = lib.mkDefault true;
  services.geoclue2.enable = lib.mkDefault true;
}
