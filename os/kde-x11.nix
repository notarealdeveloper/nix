{ plasmaPkgs }:
{ lib, pkgs, ... }:

let
  pamModules = "${plasmaPkgs.pam}/lib/security";
in
{
  services.displayManager.sessionPackages = [
    (import ./kde-x11/session.nix { inherit lib pkgs plasmaPkgs; } {
      id = "kde";
      name = "KDE";
      workspace = plasmaPkgs.kdePackages.plasma-workspace;
    })
  ];

  # The KDE and QDE lockers load PAM modules inside the pinned Plasma runtime.
  security.pam.services.kde = {
    fprintAuth = false;
    p11Auth = false;

    rules = {
      account.unix.modulePath = lib.mkForce "${pamModules}/pam_unix.so";
      auth.unix.modulePath = lib.mkForce "${pamModules}/pam_unix.so";
      auth.deny.modulePath = lib.mkForce "${pamModules}/pam_deny.so";
      password.unix.modulePath = lib.mkForce "${pamModules}/pam_unix.so";
      session.env.modulePath = lib.mkForce "${pamModules}/pam_env.so";
      session.unix.modulePath = lib.mkForce "${pamModules}/pam_unix.so";
      session.limits.modulePath = lib.mkForce "${pamModules}/pam_limits.so";
    };
  };

  services.upower.enable = true;
  services.power-profiles-daemon.enable = lib.mkDefault true;
  services.fwupd.enable = lib.mkDefault true;
  services.geoclue2.enable = lib.mkDefault true;
}
