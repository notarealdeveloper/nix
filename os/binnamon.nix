{ src }:
{ config, lib, pkgs, ... }:

let
  inherit (pkgs) cinnamon cinnamon-session cinnamon-settings-daemon;

  # Only session services start automatically. Launch GUI apps from the panel or YHWH.
  autostart = [
    "${cinnamon-settings-daemon}/etc/xdg/autostart/*.desktop"
    "${pkgs.at-spi2-core}/etc/xdg/autostart/at-spi-dbus-bus.desktop"
    "${pkgs.gnome-keyring}/etc/xdg/autostart/gnome-keyring-*.desktop"
    "${pkgs.xapp}/etc/xdg/autostart/xapp-sn-watcher.desktop"
    "${pkgs.xdg-user-dirs}/etc/xdg/autostart/xdg-user-dirs.desktop"
  ]
  ++ lib.optional config.services.touchegg.enable "${pkgs.touchegg}/etc/xdg/autostart/touchegg.desktop"
  ++ lib.optional config.services.orca.enable "${pkgs.orca}/etc/xdg/autostart/orca-autostart.desktop"
  ++ lib.optional config.services.blueman.enable "${pkgs.blueman}/etc/xdg/autostart/blueman.desktop"
  ++ map (pkg: "${pkg}/etc/xdg/autostart/ibus-daemon.desktop") (
    lib.filter (pkg: lib.getName pkg == "autostart-ibus-daemon") config.environment.systemPackages
  );

  binnamon = pkgs.runCommand "binnamon" {
    nativeBuildInputs = [ pkgs.makeWrapper ];
    passthru.providedSessions = [ "binnamon" ];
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

    for entry in ${lib.concatStringsSep " " autostart}; do
      ln -s "$entry" "$out/etc/xdg/autostart/"
    done
    install -m644 ${src}/binnamon/session/binnamon.session "$out/share/cinnamon-session/sessions/"
    substitute ${src}/binnamon/session/binnamon.desktop "$out/share/xsessions/binnamon.desktop" \
      --replace-fail '@session@' "$out/bin/binnamon-session"
    makeWrapper ${cinnamon-session}/bin/cinnamon-session "$out/bin/binnamon-session" \
      --add-flags "--session=binnamon --autostart=$out/etc/xdg/autostart" \
      --set BINNAMON_SESSION 1 \
      --set CINNAMON_JS "$out/share/binnamon/js" \
      --set XDG_CURRENT_DESKTOP X-Cinnamon \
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
  };
}
