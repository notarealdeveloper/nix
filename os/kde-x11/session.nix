{ lib, pkgs, plasmaPkgs }:
{ id
, name
, workspace
, windowManager ? plasmaPkgs.kdePackages.kwin-x11
, fileManager ? plasmaPkgs.kdePackages.dolphin
}:

let
  runtime = with plasmaPkgs.kdePackages; [
    workspace
    plasma-desktop
    windowManager
    kde-cli-tools
    kactivitymanagerd
    kded
    kglobalacceld
    kguiaddons
    kio
    kio-extras
    kmenuedit
    kscreen
    kservice
    plasma-activities
    plasma-integration
    polkit-kde-agent-1
    powerdevil
    plasma-nm
    plasma-pa
    breeze
    breeze-gtk
    breeze-icons
    ocean-sound-theme
    qqc2-breeze-style
    fileManager
    konsole
    systemsettings
  ];

  desktopDefaults = import ../../desktops/kde.nix { inherit lib pkgs plasmaPkgs workspace id; };

  sessionDefaults = pkgs.runCommand "plasma-x11-defaults" { } ''
    mkdir -p "$out/xdg-desktop-portal" "$out/share/dbus-1/services"
    cat > "$out/xdg-desktop-portal/kde-portals.conf" <<'EOF'
    [preferred]
    default=gtk
    EOF
    cat > "$out/startkderc" <<'EOF'
    [General]
    systemdBoot=false
    EOF
    cat > "$out/share/dbus-1/services/org.kde.kglobalaccel.service" <<'EOF'
    [D-BUS Service]
    Name=org.kde.kglobalaccel
    Exec=${plasmaPkgs.kdePackages.kglobalacceld}/libexec/kglobalacceld
    EOF
  '';

  session = pkgs.writeShellScript "${id}-x11-session" ''
    export PATH="${lib.makeBinPath runtime}:$PATH"
    export XDG_DATA_DIRS="${sessionDefaults}/share:${desktopDefaults}/share:${lib.makeSearchPath "share" runtime}:''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
    export XDG_CONFIG_HOME="''${XDG_CONFIG_HOME:-$HOME/.config}/${id}-x11"
    export XDG_CONFIG_DIRS="${sessionDefaults}:${desktopDefaults}:${lib.makeSearchPath "etc/xdg" runtime}:''${XDG_CONFIG_DIRS:-/etc/xdg}"
    export XDG_CURRENT_DESKTOP=KDE
    export XDG_SESSION_DESKTOP=${id}
    export XDG_SESSION_TYPE=x11
    unset WAYLAND_DISPLAY QML_IMPORT_PATH QML2_IMPORT_PATH
    # The desktop and panel applets live in Plasma packages outside the workspace.
    export QT_PLUGIN_PATH="${lib.makeSearchPath plasmaPkgs.kdePackages.qtbase.qtPluginPrefix runtime}"
    export NIXPKGS_QT6_QML_IMPORT_PATH="${lib.makeSearchPath plasmaPkgs.kdePackages.qtbase.qtQmlPrefix runtime}"

    # Earlier logins could save a profile with every shortcut unset because the daemon was missing.
    shortcuts="$XDG_CONFIG_HOME/kglobalshortcutsrc"
    if [ -f "$shortcuts" ] && ${pkgs.gawk}/bin/awk '
      /^Window Close=none,none,/ { closeUnset = 1 }
      /^Walk Through Windows=none,none,/ { switchUnset = 1 }
      /^[^[:space:]#][^=]*=/ && !/^(_k_friendly_name=|[^=]+=(none,none,|,,|$))/ { hasBinding = 1 }
      END { exit !(closeUnset && switchUnset && !hasBinding) }
    ' "$shortcuts"; then
      if backup=$(${pkgs.coreutils}/bin/mktemp "$shortcuts.pre-lightdm.XXXXXX"); then
        ${pkgs.coreutils}/bin/mv -- "$shortcuts" "$backup"
      fi
    fi

    ${desktopDefaults.configureSession} || printf '%s\n' 'Applying Plasma preferences failed' >&2

    if ! ${pkgs.coreutils}/bin/timeout 3 ${plasmaPkgs.mesa-demos}/bin/glxinfo -B 2>/dev/null \
      | ${pkgs.gnugrep}/bin/grep -q '^OpenGL renderer string:'; then
      export QT_XCB_GL_INTEGRATION=none QT_QUICK_BACKEND=software KWIN_COMPOSE=N
    fi

    # Start a private session bus for each Plasma login.
    exec ${pkgs.dbus}/bin/dbus-run-session -- ${workspace}/bin/startplasma-x11
  '';
in
pkgs.runCommand "${id}-x11" {
  nativeBuildInputs = [ pkgs.desktop-file-utils ];
  passthru.providedSessions = [ id ];
} ''
  mkdir -p "$out/share/xsessions"
  substitute ${./kde.desktop.cmake} "$out/share/xsessions/${id}.desktop" \
    --replace-fail '@name@' ${lib.escapeShellArg name} \
    --replace-fail '@session@' '${session}'
  desktop-file-validate "$out/share/xsessions/${id}.desktop"
''
