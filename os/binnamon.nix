{ src }:
{ config, lib, pkgs, ... }:

let
  inherit (pkgs) cinnamon-session cinnamon-settings-daemon;
  # Overlay the local fork revisions on the pinned sources for portable builds.
  fork = pkgs.applyPatches {
    name = "binnamon-source";
    inherit src;
    patches = [ ./binnamon/cinnamon.patch ./binnamon/tabs.patch ];
  };
  muffin = pkgs.muffin.overrideAttrs (old: {
    patches = old.patches ++ [ ./binnamon/muffin.patch ];
  });
  nemo = pkgs.nemo.overrideAttrs (old: {
    patches = old.patches ++ [ ./binnamon/nemo.patch ];
  });
  cinnamon = pkgs.cinnamon.override { inherit muffin nemo; };
  background = {
    picture-uri = "file://${./binnamon-wallpaper.png}";
    picture-options = "zoom";
    primary-color = "#3d3d38384646";
  };
  recorderPlugins = with pkgs.gst_all_1; [
    gst-plugins-base
    gst-plugins-good
  ];
  # The workspace starts session services here and manages the Nemo desktop itself.
  autostart = [
    "${cinnamon-settings-daemon}/etc/xdg/autostart/*.desktop"
    "${pkgs.at-spi2-core}/etc/xdg/autostart/at-spi-dbus-bus.desktop"
    "${pkgs.gnome-keyring}/etc/xdg/autostart/gnome-keyring-*.desktop"
    "${pkgs.xapp}/etc/xdg/autostart/xapp-sn-watcher.desktop"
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
    cp -r --no-preserve=mode ${fork}/js "$out/share/binnamon/js"
    ln -s ${cinnamon}/share/cinnamon/js/misc/config.js "$out/share/binnamon/js/misc/config.js"
    makeWrapper ${fork}/binnamon/yhwh "$out/bin/binnamon-yhwh" \
      --set-default YHWH_NODE ${pkgs.nodejs}/bin/node \
      --set-default YHWH_ELECTRON ${pkgs.electron}/bin/electron

    # Keep Cinnamon's Nix-wrapped GTK and Python dependencies for System Settings.
    stockSettings=${cinnamon}/share/cinnamon/cinnamon-settings
    binnamonSettings="$out/share/binnamon/cinnamon-settings"
    cp -rs --no-preserve=mode "$stockSettings" "$binnamonSettings"
    unlink "$binnamonSettings/cinnamon-settings.py"
    substitute ${fork}/files/usr/share/cinnamon/cinnamon-settings/cinnamon-settings.py \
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
    install -m644 ${fork}/binnamon/session/binnamon.session "$out/share/cinnamon-session/sessions/"
    substitute ${fork}/binnamon/session/binnamon.desktop "$out/share/xsessions/binnamon-session.desktop" \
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
      --set XDG_CURRENT_DESKTOP X-Cinnamon \
      --set XDG_SESSION_DESKTOP binnamon \
      --prefix GST_PLUGIN_PATH_1_0 : "${lib.makeSearchPath "lib/gstreamer-1.0" recorderPlugins}" \
      --prefix PATH : "$out/bin:${cinnamon}/bin:${nemo}/bin:${pkgs.xprop}/bin" \
      --prefix XDG_DATA_DIRS : "$out/share:${cinnamon}/share:${nemo}/share"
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

  # Cinnamon reads the command when it registers the shortcut at startup.
  services.xserver.displayManager.sessionCommands = ''
    case "''${DESKTOP_SESSION:-}" in
      cinnamon|binnamon-session)
        shortcut=/org/cinnamon/desktop/keybindings/custom-keybindings/custom0/command
        case "$(${pkgs.dconf}/bin/dconf read "$shortcut")" in
          "'binnamon-terminal'"|"'binnamon-yhwh --external-terminal'")
            ${pkgs.dconf}/bin/dconf write "$shortcut" "'terminal'"
            ;;
        esac
        ;;
    esac
  '';

  environment.systemPackages = [ pkgs.mint-themes pkgs.numix-icon-theme-circle ];
  programs.dconf.profiles.user.databases = [
    { settings."org/cinnamon/desktop/background" = background; }
  ];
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
        "org/cinnamon/desktop/background" = background;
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
