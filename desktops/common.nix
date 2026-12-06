{ lib, pkgs, ... }:

let
  inherit (import ./defaults.nix) apps browserMimeTypes;
in
{
  environment.systemPackages = [ (pkgs.callPackage ./yhwh.nix { }) ];

  environment.sessionVariables = {
    BROWSER = apps.browser.command;
    TERMINAL = apps.terminal.command;
  };

  xdg.mime.defaultApplications = lib.genAttrs browserMimeTypes (_: apps.browser.desktopId);

  xdg.terminal-exec = {
    enable = true;
    settings.default = [ apps.terminal.desktopId ];
  };
}
