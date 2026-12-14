{ config, lib, pkgs, ... }:

let
  displayManager = config.services.displayManager;
  lightdmShare = "/etc/lightdm/desktops";
  desktops = displayManager.sessionData.desktops;
  workspaces = pkgs.runCommand "lightdm-workspaces" { } ''
    mkdir -p "$out/xsessions" "$out/wayland-sessions"
    for session in cinnamon yhwh-cinnamon kde; do
      entry="${desktops}/share/xsessions/$session.desktop"
      test -f "$entry"
      ln -s "$entry" "$out/xsessions/"
    done
    ${lib.optionalString config.programs.hyprland.enable ''
      entry="${desktops}/share/wayland-sessions/hyprland.desktop"
      test -f "$entry"
      ln -s "$entry" "$out/wayland-sessions/"
    ''}
  '';
in
lib.mkIf config.services.xserver.displayManager.lightdm.enable {
  # The greeter and daemon read the same stable paths across system upgrades.
  environment.etc."lightdm/desktops".source = workspaces;
  services.displayManager.defaultSession = lib.mkDefault "cinnamon";
  services.displayManager.generic.environment.XDG_DATA_DIRS = lib.mkForce lightdmShare;
  # Refresh the menu through its stable path without ending graphical logins.
  systemd.services.display-manager.restartIfChanged = false;
  services.xserver.displayManager.lightdm = {
    extraConfig = ''
      minimum-vt = 7
      sessions-directory = ${lightdmShare}/xsessions:${lightdmShare}/wayland-sessions
    '';
    extraSeatDefaults = ''
      user-session = ${displayManager.defaultSession}
    '';
  };
}
