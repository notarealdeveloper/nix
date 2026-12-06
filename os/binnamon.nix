{ src }:
{ config, lib, pkgs, ... }:

let
  inherit (pkgs) cinnamon cinnamon-session;
  wallpaper = ./binnamon-wallpaper.png;
  lightdmShare = "/etc/lightdm/desktops";
  lightdmEnabled = config.services.xserver.displayManager.lightdm.enable;

  binnamon = pkgs.runCommand "binnamon" {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    passthru.providedSessions = [ "binnamon" ];
  } ''
    mkdir -p "$out/bin" "$out/share/xsessions" \
      "$out/share/cinnamon-session/sessions" "$out/share/binnamon"
    cp -r --no-preserve=mode ${src}/js "$out/share/binnamon/js"
    ln -s ${cinnamon}/share/cinnamon/js/misc/config.js "$out/share/binnamon/js/misc/config.js"
    makeWrapper ${src}/binnamon/yhwh "$out/bin/binnamon-yhwh" \
      --set-default YHWH_NODE ${pkgs.nodejs}/bin/node \
      --set-default YHWH_ELECTRON ${pkgs.electron}/bin/electron

    # Keep Cinnamon's Nix-wrapped GTK and Python dependencies for System Settings.
    stockSettings=${cinnamon}/share/cinnamon/cinnamon-settings
    binnamonSettings="$out/share/binnamon/cinnamon-settings"
    cp -rs --no-preserve=mode "$stockSettings" "$binnamonSettings"
    unlink "$binnamonSettings/cinnamon-settings.py"
    substitute ${src}/files/usr/share/cinnamon/cinnamon-settings/cinnamon-settings.py \
      "$binnamonSettings/cinnamon-settings.py" \
      --replace-fail '#!/usr/bin/python3' "$(head -n1 "$stockSettings/cinnamon-settings.py")" \
      --replace-fail '/usr/share/locale' '/run/current-system/sw/share/locale'
    substitute ${cinnamon}/bin/cinnamon-settings "$out/bin/cinnamon-settings" \
      --replace-fail '${cinnamon}/bin/.cinnamon-settings-wrapped' "$binnamonSettings/cinnamon-settings.py"
    chmod +x "$out/bin/cinnamon-settings" "$binnamonSettings/cinnamon-settings.py"
    wrapProgram "$out/bin/cinnamon-settings" --set BINNAMON_SESSION 1

    # Use Cinnamon's full set of session components, including the Nemo desktop.
    substitute ${cinnamon}/share/cinnamon-session/sessions/cinnamon.session \
      "$out/share/cinnamon-session/sessions/binnamon.session" \
      --replace-fail 'Name=Cinnamon' 'Name=Binnamon'
    substitute ${src}/binnamon/session/binnamon.desktop "$out/share/xsessions/binnamon.desktop" \
      --replace-fail '@session@' "$out/bin/binnamon-session" \
      --replace-fail 'YHWH desktop with Cinnamon window management' 'Binnamon desktop with Cinnamon window management'
    echo 'X-LightDM-DesktopName=X-Cinnamon' >> "$out/share/xsessions/binnamon.desktop"
    makeWrapper ${cinnamon-session}/bin/cinnamon-session "$out/bin/binnamon-session" \
      --add-flags --session=binnamon \
      --set-default BINNAMON_SESSION 1 \
      --set CINNAMON_JS "$out/share/binnamon/js" \
      --set DCONF_PROFILE binnamon \
      --set XDG_CURRENT_DESKTOP X-Cinnamon \
      --set XDG_SESSION_DESKTOP cinnamon \
      --prefix PATH : "$out/bin:${cinnamon}/bin:${pkgs.xprop}/bin" \
      --prefix XDG_DATA_DIRS : "$out/share:${cinnamon}/share"
  '';
in
{
  assertions = [
    {
      assertion = cinnamon.version == "6.6.9";
      message = "The Binnamon shell is based on Cinnamon 6.6.9 and needs the matching runtime.";
    }
  ];

  services.displayManager = {
    sessionPackages = [ binnamon ];
    defaultSession = "binnamon";
    generic.environment.XDG_DATA_DIRS = lib.mkIf lightdmEnabled (lib.mkForce lightdmShare);
  };

  # LightDM reads its directory list at startup. Keep those paths stable across
  # rebuilds so the daemon and greeter see the same session entries. A daemon
  # started before this configuration needs one restart to use the stable path.
  environment.etc."lightdm/desktops" = lib.mkIf lightdmEnabled {
    source = "${config.services.displayManager.sessionData.desktops}/share";
  };
  services.xserver.displayManager.lightdm = lib.mkIf lightdmEnabled {
    extraConfig = ''
      sessions-directory = ${lightdmShare}/xsessions:${lightdmShare}/wayland-sessions
    '';
    extraSeatDefaults = ''
      user-session = ${config.services.displayManager.defaultSession}
    '';
  };

  environment.systemPackages = [ pkgs.mint-themes pkgs.numix-icon-theme-circle ];
  programs.dconf.profiles.binnamon.databases = [
    {
      settings = {
        "org/cinnamon" = {
          panels-enabled = [ "1:0:bottom" ];
          panels-height = [ "1:40" ];
          enabled-applets = [
            "panel1:left:0:menu@cinnamon.org:0"
            "panel1:left:1:separator@cinnamon.org:1"
            "panel1:left:2:panel-launchers@cinnamon.org:15"
            "panel1:left:3:window-list@cinnamon.org:16"
            "panel1:right:2:systray@cinnamon.org:3"
            "panel1:right:3:xapp-status@cinnamon.org:4"
            "panel1:right:4:notifications@cinnamon.org:5"
            "panel1:right:5:printers@cinnamon.org:6"
            "panel1:right:6:removable-drives@cinnamon.org:7"
            "panel1:right:7:keyboard@cinnamon.org:8"
            "panel1:right:8:favorites@cinnamon.org:9"
            "panel1:right:9:network@cinnamon.org:10"
            "panel1:right:10:sound@cinnamon.org:11"
            "panel1:right:11:power@cinnamon.org:12"
            "panel1:right:12:calendar@cinnamon.org:13"
            "panel1:right:13:cornerbar@cinnamon.org:14"
          ];
          next-applet-id = lib.gvariant.mkInt32 17;
        };
        "org/cinnamon/desktop/background" = {
          picture-uri = "file://${wallpaper}";
          picture-options = "zoom";
          primary-color = "#3d3d38384646";
        };
        "org/cinnamon/desktop/interface" = {
          cursor-theme = "Bibata-Modern-Classic";
          font-name = "Noto Sans 10";
          gtk-theme = "Mint-Y-Red";
          icon-theme = "Numix-Circle";
        };
        "org/cinnamon/desktop/wm/preferences" = {
          num-workspaces = lib.gvariant.mkInt32 4;
          theme = "Mint-Y";
          titlebar-font = "Noto Sans Bold 10";
        };
        "org/cinnamon/theme".name = "Mint-Y-Dark-Aqua";
        "org/nemo/desktop" = {
          font = "Noto Sans 10";
          volumes-visible = false;
        };
      };
    }
  ];
}
