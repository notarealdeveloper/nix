{ src, binnamonPkgs }:
{ config, lib, pkgs, ... }:

let
  inherit (binnamonPkgs) cinnamon-screensaver cinnamon-session cinnamon-settings-daemon xapp;
  muffin = binnamonPkgs.muffin.overrideAttrs (old: {
    patches = old.patches ++ [ ./binnamon/muffin.patch ];
  });
  nemo = binnamonPkgs.nemo.overrideAttrs (old: {
    patches = old.patches ++ [ ./binnamon/nemo.patch ];
  });
  cinnamon = binnamonPkgs.cinnamon.override { inherit muffin nemo; };
  sessionRuntime = [ cinnamon cinnamon-screensaver nemo xapp ];
  # The Cinnamon option moved out of services.xserver on newer NixOS pins.
  cinnamonConfig = config.services.desktopManager.cinnamon or config.services.xserver.desktopManager.cinnamon;
  settingsOverrides = binnamonPkgs.cinnamon-gsettings-overrides.override {
    inherit cinnamon muffin nemo;
    inherit (cinnamonConfig) extraGSettingsOverrides extraGSettingsOverridePackages;
  };
  desktop = import ../desktops/cinnamon.nix { inherit pkgs; };
  defaults = import ../desktops/defaults.nix { inherit lib; };
  conky = import ../desktops/conky.nix { inherit lib pkgs; };
  recorderPlugins = with binnamonPkgs.gst_all_1; [
    gst-plugins-base
    gst-plugins-good
  ];
  # The workspace starts session services here and manages the Nemo desktop itself.
  autostart = [
    "${cinnamon-settings-daemon}/etc/xdg/autostart/*.desktop"
    "${pkgs.at-spi2-core}/etc/xdg/autostart/at-spi-dbus-bus.desktop"
    "${pkgs.gnome-keyring}/etc/xdg/autostart/gnome-keyring-*.desktop"
    "${xapp}/etc/xdg/autostart/xapp-sn-watcher.desktop"
    "${pkgs.xdg-user-dirs}/etc/xdg/autostart/xdg-user-dirs.desktop"
  ]
  ++ lib.optional config.services.touchegg.enable "${pkgs.touchegg}/etc/xdg/autostart/touchegg.desktop"
  ++ lib.optional config.services.orca.enable "${pkgs.orca}/etc/xdg/autostart/orca-autostart.desktop"
  ++ lib.optional config.services.blueman.enable "${pkgs.blueman}/etc/xdg/autostart/blueman.desktop";

  binnamon = pkgs.runCommand "binnamon" {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    passthru.providedSessions = [ "binnamon-session" ];
  } ''
    mkdir -p "$out/bin" "$out/share/xsessions" \
      "$out/share/cinnamon-session/sessions" "$out/share/binnamon" "$out/etc/xdg/autostart"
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

    for entry in ${lib.concatStringsSep " " autostart}; do
      if [ -f "$entry" ]; then ln -s "$entry" "$out/etc/xdg/autostart/"; fi
    done
    ${lib.optionalString (conky.enable && builtins.elem "binnamon" defaults.systemMonitor.sessions) ''
      install -m644 ${pkgs.writeText "conky.desktop" conky.desktopEntry} "$out/etc/xdg/autostart/conky.desktop"
    ''}
    install -m644 ${src}/binnamon/session/binnamon.session "$out/share/cinnamon-session/sessions/"
    substitute ${src}/binnamon/session/binnamon.desktop "$out/share/xsessions/binnamon-session.desktop" \
      --replace-fail '@session@' "$out/bin/binnamon-session" \
      --replace-fail 'YHWH desktop with Cinnamon window management' 'Binnamon desktop with the YHWH window workspace'
    echo 'X-LightDM-DesktopName=X-Cinnamon' >> "$out/share/xsessions/binnamon-session.desktop"

    makeWrapper ${cinnamon-session}/bin/cinnamon-session "$out/bin/binnamon-session" \
      --add-flags "--session=binnamon --autostart=$out/etc/xdg/autostart" \
      --set BINNAMON_SESSION 1 \
      --set BINNAMON_NEMO_DESKTOP ${nemo}/bin/nemo-desktop \
      --set BINNAMON_SCREEN_RECORDER 1 \
      --set CINNAMON_JS "$out/share/binnamon/js" \
      --set DCONF_PROFILE binnamon \
      --set NIX_GSETTINGS_OVERRIDES_DIR "${settingsOverrides}/share/gsettings-schemas/nixos-gsettings-overrides/glib-2.0/schemas" \
      --set XDG_CURRENT_DESKTOP X-Cinnamon \
      --set XDG_SESSION_DESKTOP binnamon \
      --prefix GST_PLUGIN_PATH_1_0 : "${lib.makeSearchPath "lib/gstreamer-1.0" recorderPlugins}" \
      --prefix PATH : "$out/bin:${lib.makeBinPath (sessionRuntime ++ [ pkgs.xprop ])}" \
      --prefix XDG_DATA_DIRS : "$out/share:${lib.makeSearchPath "share" sessionRuntime}"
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
    defaultSession = "binnamon-session";
  };

  programs.dconf.profiles.user.databases = [
    { settings = desktop.dconf; }
  ];
  programs.dconf.profiles.binnamon.databases = [
    {
      settings = desktop.binnamonDconf;
      locks = desktop.binnamonDconfLocks;
    }
  ];
}
