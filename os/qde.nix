{ src }:
{ config, lib, pkgs, ... }:

let
  inherit (pkgs.kdePackages) dolphin plasma-workspace;
  sessionSource = "${src}/qde";
  python = pkgs.python3.withPackages (ps: [ ps.pygobject3 ]);
  recorder = pkgs.kdePackages.callPackage (
    { stdenv, cmake, wrapQtAppsHook, qtbase, qtdeclarative, qtwayland, kpipewire
    , layer-shell-qt, plasma-wayland-protocols, wayland }:
    stdenv.mkDerivation {
      pname = "qde-recorder";
      version = "1";
      src = "${sessionSource}/recording";
      nativeBuildInputs = [ cmake wrapQtAppsHook wayland ];
      buildInputs = [ qtbase qtdeclarative qtwayland kpipewire layer-shell-qt plasma-wayland-protocols wayland ];
    }
  ) { };
  qde = pkgs.runCommand "qde" {
    nativeBuildInputs = [ pkgs.makeWrapper pkgs.desktop-file-utils ];
    passthru.providedSessions = [ "qde" ];
  } ''
    mkdir -p "$out/bin" "$out/share/wayland-sessions" "$out/etc/xdg/autostart"
    cp -r ${sessionSource} "$out/share/qde"
    chmod -R u+w "$out/share/qde"
    patchShebangs "$out/share/qde"

    # Conky's autostart script stops instances in other sessions.
    cat > "$out/etc/xdg/autostart/conky.desktop" <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=Conky
    Hidden=true
    EOF

    makeWrapper "$out/share/qde/session/start" "$out/bin/qde-session" \
      --set QDE_PLASMA ${plasma-workspace}/bin/startplasma-wayland \
      --set QDE_PLASMAWINDOWED ${plasma-workspace}/bin/plasmawindowed \
      --set QDE_PYTHON ${python}/bin/python3 \
      --set QDE_DOLPHIN ${dolphin}/bin/dolphin \
      --set QDE_RECORDER ${recorder}/bin/qde-recorder \
      --set QDE_WALLPAPER ${./binnamon-wallpaper.png} \
      --set-default YHWH_NODE ${pkgs.nodejs}/bin/node \
      --set-default YHWH_ELECTRON ${pkgs.electron}/bin/electron \
      --set-default XDG_CONFIG_DIRS /etc/xdg \
      --prefix XDG_CONFIG_DIRS : "$out/etc/xdg" \
      --prefix GI_TYPELIB_PATH : "${lib.getLib pkgs.glib}/lib/girepository-1.0" \
      --prefix PATH : "${lib.makeBinPath [ pkgs.coreutils pkgs.glib pkgs.systemd ]}"

    substitute "$out/share/qde/session/qde.desktop" "$out/share/wayland-sessions/qde.desktop" \
      --replace-fail '@session@' "$out/bin/qde-session"
    desktop-file-validate "$out/share/wayland-sessions/qde.desktop"
  '';
in
{
  options.services.desktopManager.qde.enable = lib.mkEnableOption "the QDE desktop session";

  config = lib.mkIf config.services.desktopManager.qde.enable {
    services.desktopManager.plasma6 = {
      enable = true;
      enableQt5Integration = false;
    };
    programs.kde-pim.enable = false;

    services.displayManager.sessionPackages = [ qde ];
  };
}
