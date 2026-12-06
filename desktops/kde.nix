{ lib, pkgs, plasmaPkgs, workspace }:

let
  defaults = import ./defaults.nix;
  apps = defaults.apps // {
    fileManager.desktopId = "org.kde.dolphin.desktop";
    settings.desktopId = "systemsettings.desktop";
  };
  launchers = map (app: "applications:${apps.${app}.desktopId}") defaults.panel;

  panelLayout = pkgs.writeText "wnix-plasma-layout.js" ''
    const workspaces = desktops();
    if (workspaces.length === 0) {
      throw new Error("Waiting for Plasma to load the desktop layout");
    }
    for (const desktop of workspaces) {
      desktop.wallpaperPlugin = "org.kde.image";
      desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
      desktop.writeConfig("Image", ${builtins.toJSON "file://${defaults.wallpaper}"});
      desktop.reloadConfig();
    }

    let panel = panels().find(candidate => candidate.location === "bottom");
    if (!panel) {
      const previousPanels = panels().map(candidate => candidate.id);
      loadTemplate("org.kde.plasma.desktop.defaultPanel");
      panel = panels().find(candidate => !previousPanels.includes(candidate.id));
      panel.location = "bottom";
    }

    const iconTasks = "org.kde.plasma.icontasks";
    const taskManager = panel.widgets(iconTasks)[0]
      || panel.widgets("org.kde.plasma.taskmanager")[0]
      || panel.addWidget(iconTasks);
    taskManager.currentConfigGroup = ["General"];
    const pins = ${builtins.toJSON launchers};
    const previousPins = taskManager.readConfig("launchers", "").split(",");
    const preferredPins = ["preferred://browser", "preferred://filemanager", "preferred://terminal"];
    const customPins = previousPins.filter(pin => pin && !pins.includes(pin) && !preferredPins.includes(pin));
    taskManager.writeConfig("launchers", pins.concat(customPins).join(","));
    taskManager.reloadConfig();
  '';

  colorScheme = "PillarOfFire";
  applyDefaults = pkgs.writeShellScript "wnix-plasma-defaults" ''
    set -eu
    marker="$XDG_CONFIG_HOME/.wnix-plasma-defaults"
    if [ -f "$marker" ] && [ "$(${pkgs.coreutils}/bin/cat "$marker")" = ${panelLayout} ]; then
      exit 0
    fi

    script=$(${pkgs.coreutils}/bin/cat ${panelLayout})
    # The shell can acquire its D-Bus name before it finishes loading the applets.
    for attempt in {1..20}; do
      if result=$(${pkgs.glib.bin}/bin/gdbus call --session --timeout 3 \
        --dest org.kde.plasmashell --object-path /PlasmaShell \
        --method org.kde.PlasmaShell.evaluateScript "$script" 2>&1); then
        ${workspace}/bin/plasma-apply-colorscheme ${colorScheme}
        printf '%s\n' ${panelLayout} > "$marker"
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep 1
    done
    printf '%s\n' "$result" >&2
    exit 1
  '';
in
pkgs.runCommand "wnix-plasma-desktop-defaults" { } ''
  mkdir -p "$out/share/color-schemes" "$out/autostart"

  # Retain Breeze Dark's semantic colors and give surfaces and accents a warm palette.
  sed -e '/^Name\[/d' \
      -e 's/^Name=Breeze Dark$/Name=Pillar of Fire/' \
      -e 's/^ColorScheme=BreezeDark$/ColorScheme=${colorScheme}/' \
      -e 's/^BackgroundNormal=61,174,233$/BackgroundNormal=127,66,31/' \
      -e 's/61,174,233/239,177,94/g' \
      -e 's/29,153,243/242,181,111/g' \
      -e 's/30,87,116/86,53,35/g' \
      -e 's/41,44,48/45,36,33/g' \
      -e 's/32,35,38/35,28,26/g' \
      -e 's/20,22,24/25,21,20/g' \
      -e 's/39,44,49/57,40,33/g' \
      -e 's/32,36,40/38,30,28/g' \
      ${plasmaPkgs.kdePackages.breeze}/share/color-schemes/BreezeDark.colors \
      > "$out/share/color-schemes/${colorScheme}.colors"

  cat > "$out/autostart/wnix-plasma-defaults.desktop" <<'EOF'
  [Desktop Entry]
  Type=Application
  Name=Plasma desktop defaults
  Exec=${applyDefaults}
  OnlyShowIn=KDE;
  NoDisplay=true
  X-KDE-autostart-phase=2
  EOF

  cat > "$out/kdeglobals" <<'EOF'
  [General]
  TerminalApplication=${apps.terminal.command}
  TerminalService=${apps.terminal.desktopId}
  EOF

  cat > "$out/kde-mimeapps.list" <<'EOF'
  [Default Applications]
  ${lib.concatMapStringsSep "\n" (mime: "${mime}=${apps.browser.desktopId};") defaults.browserMimeTypes}
  inode/directory=${apps.fileManager.desktopId};
  EOF
''
