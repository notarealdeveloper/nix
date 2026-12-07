{ lib, pkgs, plasmaPkgs, workspace, id }:

let
  defaults = import ./defaults.nix { inherit lib; };
  apps = defaults.appsFor {
    fileManager = "dolphin";
    settings = {
      desktopId = "systemsettings.desktop";
      command = "systemsettings";
    };
  };
  launchers = map (app: "applications:${apps.${app}.desktopId}") defaults.panel;
  hasApplet = name: lib.any (applet: applet.name == name) defaults.applets;
  widgets = {
    menu = "org.kde.plasma.kickoff";
    separator = "org.kde.plasma.marginsseparator";
    launchers = "org.kde.plasma.icontasks";
    task-list = "org.kde.plasma.icontasks";
    workspaces = "org.kde.plasma.pager";
    tray = "org.kde.plasma.systemtray";
    app-status = "org.kde.plasma.systemtray";
    clock = "org.kde.plasma.digitalclock";
    show-desktop = "org.kde.plasma.showdesktop";
  };
  trayItems = {
    notifications = "org.kde.plasma.notifications";
    printers = "org.kde.plasma.printmanager";
    removable-drives = "org.kde.plasma.devicenotifier";
    keyboard = "org.kde.plasma.keyboardlayout";
    network = "org.kde.plasma.networkmanagement";
    sound = "org.kde.plasma.volume";
    battery = "org.kde.plasma.battery";
    backlight = "org.kde.plasma.brightness";
  };
  panelWidgets = lib.unique (lib.concatMap (name:
    lib.optional (builtins.hasAttr name widgets || builtins.hasAttr name trayItems)
      (widgets.${name} or widgets.tray)
  ) (map (applet: applet.name) defaults.applets));
  clockFormat = defaults.clock.format or "";
  # Plasma renders time and date separately and uses Qt's tokens for custom dates.
  dateFormat = lib.trim (builtins.head (lib.splitString "%" (lib.replaceStrings
    [ "%A" "%a" "%B" "%b" "%d" "%e" "%Y" "%y" "%m" ]
    [ "dddd" "ddd" "MMMM" "MMM" "dd" "d" "yyyy" "yy" "MM" ] clockFormat)));
  clockDate = lib.removeSuffix "," dateFormat;
  twentyFourHour = lib.hasInfix "%H" clockFormat || lib.hasInfix "%k" clockFormat;
  panelPosition = defaults.panelSettings.position or "bottom";

  workspaceNumbers = map toString (lib.range 1 20);
  directions = [ "Left" "Right" "Up" "Down" ];
  native = lib.mapAttrs (_: key: { group = "kwin"; inherit key; }) ({
    decrease-opacity = "Decrease Opacity";
    increase-opacity = "Increase Opacity";
    minimize-window = "Window Minimize";
    show-desktop = "Show Desktop";
    maximize-window = "Window Maximize";
    close-window = "Window Close";
    fullscreen-window = "Window Fullscreen";
  } // lib.genAttrs' directions (direction:
    lib.nameValuePair "focus-${lib.toLower direction}" "Switch Window ${direction}"
  ) // lib.genAttrs' workspaceNumbers (number:
    lib.nameValuePair "switch-workspace-${number}" "Switch to Desktop ${number}"
  ) // lib.genAttrs' workspaceNumbers (number:
    lib.nameValuePair "move-to-workspace-${number}" "Window to Desktop ${number}"
  )) // {
    application-menu = { group = "plasmashell"; key = "activate application launcher"; };
  };
  capture = flags: "${pkgs.gnome-screenshot}/bin/gnome-screenshot ${flags}";
  nativeCommands = {
    open-home = "exec ${apps.file-manager.command} \"$HOME\"";
    open-terminal-here = ''
      directory=$(get-active-window-cwd) || directory=
      cd -- "''${directory:-$HOME/Desktop}" || cd -- "$HOME"
      exec ${defaults.commandFor apps "open-terminal"}
    '';
    screenshot-screen = capture "";
    screenshot-screen-copy = capture "-c";
    screenshot-area = capture "-a";
    screenshot-area-copy = capture "-a -c";
    screenshot-window = capture "-w";
    screenshot-window-copy = capture "-w -c";
    exit-session = "${pkgs.glib.bin}/bin/gdbus call --session --dest org.kde.Shutdown --object-path /Shutdown --method org.kde.Shutdown.logout";
    restart-desktop = "exec ${workspace}/bin/plasmashell --replace";
  };
  commandFor = action:
    if action == "restart-system-monitor" && !builtins.elem id defaults.systemMonitor.sessions then null else
    nativeCommands.${action} or (defaults.commandFor apps action);
  qtKey = key: {
    space = "Space";
    Space = "Space";
    XF86Explorer = "Explorer";
  }.${key} or (if builtins.stringLength key == 1 then lib.toUpper key else key);
  qtChord = binding: lib.concatStringsSep "+"
    (map (modifier: if modifier == "Super" then "Meta" else modifier)
      (lib.filter (modifier: builtins.elem modifier binding.modifiers) [ "Super" "Ctrl" "Alt" "Shift" ])
      ++ [ (qtKey binding.key) ]);
  usableBindings = lib.filter (binding: !lib.hasSuffix "_L" binding.key && !lib.hasSuffix "_R" binding.key) defaults.bindings;
  bindings = lib.groupBy (binding: binding.action) usableBindings;
  chordsFor = action: map qtChord (bindings.${action} or []);
  commanded = lib.filter (action: commandFor action != null) (builtins.attrNames bindings);
  desktopId = action: "wnix-shortcut-${builtins.substring 0 16 (builtins.hashString "sha256" action)}.desktop";
  desktopFiles = map (action: pkgs.writeText (desktopId action) ''
    [Desktop Entry]
    Type=Application
    Name=${action}
    Exec=${pkgs.writeShellScript "wnix-plasma-shortcut" (commandFor action)}
    StartupNotify=false
    X-KDE-GlobalAccel-CommandShortcut=true
    X-KDE-Shortcuts=${lib.concatStringsSep "," (chordsFor action)}
  '') commanded;
  managedChords = lib.concatMap chordsFor
    (commanded ++ lib.filter (action: builtins.hasAttr action native) (builtins.attrNames bindings));
  serviceKey = id: key: { group = "services][${id}"; inherit key; };
  nativeShortcut = group: key: { inherit group key; };
  shortcutEntries =
    lib.concatMap (action:
      lib.optional (chordsFor action != [] || builtins.elem action defaults.disabledBindings)
        (native.${action} // { chords = chordsFor action; })
    ) (builtins.attrNames native)
    ++ map (action: serviceKey (desktopId action) "_launch" // { chords = chordsFor action; }) commanded
    ++ lib.optionals (builtins.elem "builtin-terminal" defaults.disabledBindings)
      (map (terminal: serviceKey terminal "_launch" // { chords = []; }) [
        "com.mitchellh.ghostty.desktop"
        "org.kde.konsole.desktop"
      ]);
  # Conflicting stock shortcuts also need an override on a clean profile, before
  # their owners have had a chance to populate kglobalshortcutsrc.
  stockShortcuts = [
    (serviceKey "org.kde.dolphin.desktop" "_launch" // { chords = [ "Meta+E" ]; })
    (serviceKey "org.kde.spectacle.desktop" "_launch" // { chords = [ "Print" "Meta+Shift+S" ]; })
    (serviceKey "my-yhwh.desktop" "_launch" // { chords = [ "Ctrl+Alt+Shift+Y" ]; })
    (nativeShortcut "my-yhwh.desktop" "_launch" // { chords = [ "Ctrl+Alt+Shift+Y" ]; })
    (nativeShortcut "org_kde_powerdevil" "powerProfile" // { chords = [ "Battery" "Meta+B" ]; })
    (nativeShortcut "plasmashell" "manage activities" // { chords = [ "Meta+Q" ]; })
    (nativeShortcut "plasmashell" "next activity" // { chords = [ "Meta+A" ]; })
    (nativeShortcut "plasmashell" "show-on-mouse-pos" // { chords = [ "Meta+V" ]; })
    (nativeShortcut "kwin" "Window Operations Menu" // { chords = [ "Alt+F3" ]; })
    (nativeShortcut "kwin" "Window Minimize" // { chords = [ "Meta+PgDown" ]; })
  ] ++ map (direction:
    nativeShortcut "kwin" "Window Quick Tile ${if direction == "Up" then "Top" else if direction == "Down" then "Bottom" else direction}"
      // { chords = [ "Meta+${direction}" ]; }
  ) directions ++ map (number:
    nativeShortcut "plasmashell" "activate task manager entry ${number}" // { chords = [ "Meta+${number}" ]; }
  ) (map toString (lib.range 1 9));
  workspaceCount = lib.foldl' (count: number:
    if chordsFor "switch-workspace-${number}" != [] || chordsFor "move-to-workspace-${number}" != []
    then lib.max count (lib.toInt number) else count
  ) 1 workspaceNumbers;
  fileManager = defaults.fileManager;
  appearance = defaults.appearance;
  theme = import ./appearance.nix { inherit pkgs; };
  gtkSettings = {
    gtk-theme-name = theme.gtk.name;
    gtk-icon-theme-name = theme.icons.name;
    gtk-application-prefer-dark-theme = theme.pillarInterface;
  };
  qtFont = value:
    let
      parts = builtins.match "(.+) ([0-9]+([.][0-9]+)?)" value;
      face = builtins.elemAt parts 0;
      size = builtins.elemAt parts 1;
      bold = lib.hasSuffix " Bold" face;
      family = lib.removeSuffix " Bold" face;
    in
    if parts == null then value else "${family},${size},-1,5,${if bold then "75" else "50"},0,0,0,0,0";
  xdgConfig = {
    kdeglobals = {
      General = {
        TerminalApplication = apps.terminal.command;
        TerminalService = apps.terminal.desktopId;
      } // lib.optionalAttrs (appearance ? interface-font) {
        font = qtFont appearance.interface-font;
        menuFont = qtFont appearance.interface-font;
        toolBarFont = qtFont appearance.interface-font;
      } // lib.optionalAttrs (appearance ? monospace-font) {
        fixed = qtFont appearance.monospace-font;
      };
      Icons = lib.optionalAttrs (appearance ? icon-theme) { Theme = theme.icons.name; };
      WM = lib.optionalAttrs (appearance ? titlebar-font) { activeFont = qtFont appearance.titlebar-font; };
      RecentDocuments = lib.optionalAttrs (defaults.privacy ? remember-recent-files) {
        UseRecent = defaults.privacy.remember-recent-files;
      };
    };
    "gtk-3.0/settings.ini".Settings = gtkSettings;
    "gtk-4.0/settings.ini".Settings = gtkSettings // {
      gtk-interface-color-scheme = if theme.pillarInterface then "dark" else "default";
    };
    kcminputrc = {
      Mouse = lib.optionalAttrs (appearance ? cursor-theme) { cursorTheme = appearance.cursor-theme; };
      Keyboard = lib.optionalAttrs (defaults.input ? repeat-delay && defaults.input ? repeat-interval && defaults.input.repeat-interval > 0) {
        RepeatDelay = defaults.input.repeat-delay;
        RepeatRate = 1000.0 / defaults.input.repeat-interval;
      };
    };
    "kactivitymanagerd-pluginsrc"."Plugin-org.kde.ActivityManager.Resources.Scoring" =
      lib.optionalAttrs (defaults.privacy ? remember-recent-files) {
        what-to-remember = if defaults.privacy.remember-recent-files then 0 else 2;
      };
    kxkbrc.Layout = {
      Options = lib.concatStringsSep "," defaults.xkbOptions;
      ResetOldOptions = true;
    };
  } // lib.optionalAttrs (workspaceCount > 1) {
    kwinrc.Desktops.Number = workspaceCount;
  } // lib.optionalAttrs (fileManager != {}) {
    dolphinrc = {
      General =
        lib.optionalAttrs (fileManager ? full-path-titles) { ShowFullPathInTitlebar = fileManager.full-path-titles; }
        // lib.optionalAttrs (fileManager ? location-entry) { EditableUrl = fileManager.location-entry; };
      DetailsMode =
        lib.optionalAttrs (fileManager ? expand-folders) { ExpandableFolders = fileManager.expand-folders; }
        // lib.optionalAttrs (fileManager ? list-zoom) {
          IconSize = { smallest = 16; smaller = 22; small = 24; standard = 32; large = 48; larger = 64; largest = 96; }.${fileManager.list-zoom};
        };
    };
  };
  dolphinView = {
    Dolphin = { Version = 4; }
      // lib.optionalAttrs (fileManager ? view) { ViewMode = { icons = 0; list = 1; compact = 2; }.${fileManager.view}; }
      // lib.optionalAttrs (fileManager ? thumbnails) { PreviewsShown = fileManager.thumbnails != "never"; };
    Settings = lib.optionalAttrs (fileManager ? show-hidden) { HiddenFilesShown = fileManager.show-hidden; };
  };
  present = value: if builtins.isBool value then lib.boolToString value else toString value;
  writeSettings = file: groups: lib.concatStrings (lib.mapAttrsToList (group: entries:
    lib.concatStrings (lib.mapAttrsToList (key: value: ''
      ${plasmaPkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file "${file}" --group ${lib.escapeShellArg group} --key ${lib.escapeShellArg key} ${lib.escapeShellArg (present value)}
    '') entries)
  ) groups);

  shortcutConfig = pkgs.writeText "wnix-plasma-shortcuts.json" (builtins.toJSON {
    inherit shortcutEntries stockShortcuts managedChords;
  });
  installShortcuts = pkgs.writeText "wnix-plasma-shortcuts.py" ''
    import json
    import os
    from pathlib import Path
    import re
    import sys
    from tempfile import NamedTemporaryFile

    config = Path(os.environ["XDG_CONFIG_HOME"])
    shortcuts = config / "kglobalshortcutsrc"
    state = config / ".wnix-plasma-shortcuts.json"
    spec = json.loads(Path(sys.argv[1]).read_text())

    def write(path, content):
        if path.exists() and path.read_text() == content:
            return
        with NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as output:
            output.write(content)
        os.replace(output.name, path)

    # KGlobalAccel uses KConfig::SimpleConfig, which reads only the session's
    # writable file. Merge just the managed keys and keep their previous values.
    groups = {}
    group = groups.setdefault("", {})
    if shortcuts.exists():
        for index, line in enumerate(shortcuts.read_text().splitlines()):
            if header := re.fullmatch(r"\[(.*)\]", line):
                group = groups.setdefault(header[1], {})
            elif "=" in line and not line.startswith("#"):
                key, value = line.split("=", 1)
                group[key] = value
            elif line:
                group[index] = line

    def current_keys(group, value):
        if value is None:
            return None
        return (value if group.startswith("services][") else value.split(",", 1)[0]).split(r"\t")

    previous = json.loads(state.read_text()) if state.exists() else []
    for group, key, old, applied in previous:
        entries = groups.get(group, {})
        if current_keys(group, entries.get(key)) == current_keys(group, applied):
            if old is None:
                entries.pop(key, None)
            else:
                entries[key] = old

    desired = {(item["group"], item["key"]): item["chords"] for item in spec["shortcutEntries"]}
    occupied = set(spec["managedChords"])
    existing = {
        (group, key): current_keys(group, value)
        for group, entries in groups.items()
        for key, value in entries.items()
        if isinstance(key, str) and key != "_k_friendly_name" and (group.startswith("services][") or value.count(",") >= 2)
    }
    for item in spec["stockShortcuts"]:
        existing.setdefault((item["group"], item["key"]), item["chords"])
    # The former setup script used this fixed desktop ID. The new shortcut can
    # move or disappear independently of that legacy local desktop file.
    desired["services][my-yhwh.desktop", "_launch"] = []
    for (group, key), chords in existing.items():
        if occupied.intersection(chords):
            desired.setdefault((group, key), [chord for chord in chords if chord not in occupied])

    saved = []
    for (group, key), chords in desired.items():
        entries = groups.setdefault(group, {})
        old = entries.get(key)
        value = r"\t".join(chords) or "none"
        if not group.startswith("services]["):
            suffix = old.split(",", 1)[1] if old and "," in old else "none," + key
            value += "," + suffix
        if old != value:
            entries[key] = value
            saved.append((group, key, old, value))

    lines = []
    for group, entries in groups.items():
        if entries:
            if group:
                lines.extend(("", f"[{group}]"))
            lines.extend(f"{key}={value}" if isinstance(key, str) else value for key, value in entries.items())
    write(state, json.dumps(saved, indent=2) + "\n")
    write(shortcuts, "\n".join(lines).lstrip("\n") + "\n")
  '';
  configureSession = pkgs.writeShellScript "wnix-plasma-configure-session" ''
    set -eu
    ${pkgs.coreutils}/bin/mkdir -p "$XDG_CONFIG_HOME"/gtk-{3,4}.0
    ${pkgs.python3}/bin/python3 ${installShortcuts} ${shortcutConfig}
    ${lib.concatStrings (lib.mapAttrsToList (file: writeSettings "$XDG_CONFIG_HOME/${file}") xdgConfig)}
    ${lib.optionalString (fileManager != {}) ''
      dolphin_view="''${XDG_DATA_HOME:-$HOME/.local/share}/dolphin/view_properties/global"
      ${pkgs.coreutils}/bin/mkdir -p "$dolphin_view"
      ${writeSettings "$dolphin_view/.directory" dolphinView}
    ''}
  '';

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

    const marker = "wnixPanel";
    let panel = panels().find(candidate => candidate.readConfig(marker, false))
      || panels().find(candidate => candidate.location === ${builtins.toJSON panelPosition});
    if (!panel) {
      const previousPanels = panels().map(candidate => candidate.id);
      loadTemplate("org.kde.plasma.desktop.defaultPanel");
      panel = panels().find(candidate => !previousPanels.includes(candidate.id));
    }
    if (!panel) throw new Error("Waiting for Plasma to load the panel");
    panel.writeConfig(marker, true);
    panel.location = ${builtins.toJSON panelPosition};
    ${lib.optionalString (defaults.panelSettings ? height) "panel.height = ${toString defaults.panelSettings.height};"}

    const desired = ${builtins.toJSON panelWidgets};
    const managed = ${builtins.toJSON (lib.unique (builtins.attrValues widgets ++ [ "org.kde.plasma.taskmanager" ]))};
    for (const plugin of managed) {
      if (!desired.includes(plugin)) {
        for (const widget of panel.widgets(plugin)) widget.remove();
      }
    }
    for (const plugin of desired) {
      if (panel.widgets(plugin).length === 0) panel.addWidget(plugin);
    }

    const taskManager = panel.widgets(${builtins.toJSON widgets.launchers})[0];
    if (taskManager) {
      taskManager.currentConfigGroup = ["General"];
      taskManager.writeConfig("launchers", ${builtins.toJSON (lib.concatStringsSep "," (lib.optionals (hasApplet "launchers") launchers))});
      taskManager.reloadConfig();
    }

    const menu = panel.widgets(${builtins.toJSON widgets.menu})[0];
    ${lib.optionalString (defaults.panelSettings ? menu-icon) ''
      if (menu) {
        menu.currentConfigGroup = ["General"];
        menu.writeConfig("icon", ${builtins.toJSON defaults.panelSettings.menu-icon});
        menu.reloadConfig();
      }
    ''}

    const tray = panel.widgets(${builtins.toJSON widgets.tray})[0];
    if (tray) {
      tray.currentConfigGroup = ["General"];
      const managedItems = ${builtins.toJSON (builtins.attrValues trayItems)};
      const enabledItems = ${builtins.toJSON (map (applet: trayItems.${applet.name})
        (lib.filter (applet: builtins.hasAttr applet.name trayItems) defaults.applets))};
      for (const [key, items] of [["knownItems", managedItems], ["extraItems", enabledItems], ["shownItems", enabledItems], ["hiddenItems", []]]) {
        const old = tray.readConfig(key, "").split(",").filter(item => item && !managedItems.includes(item));
        tray.writeConfig(key, old.concat(items).join(","));
      }
      tray.reloadConfig();
    }

    const clock = panel.widgets(${builtins.toJSON widgets.clock})[0];
    if (clock) {
      clock.currentConfigGroup = ["Appearance"];
      clock.writeConfig("showDate", ${builtins.toJSON (clockDate != "")});
      clock.writeConfig("dateFormat", "custom");
      clock.writeConfig("customDateFormat", ${builtins.toJSON clockDate});
      clock.writeConfig("dateDisplayFormat", 1);
      clock.writeConfig("use24hFormat", ${if twentyFourHour then "2" else "0"});
      clock.writeConfig("showSeconds", ${if defaults.clock.show-seconds or (lib.hasInfix "%S" clockFormat) then "2" else "0"});
      clock.reloadConfig();
    }
  '';

  colorScheme = theme.id;
  rgb = color: lib.concatMapStringsSep "," (index:
    toString (lib.fromHexString (builtins.substring index 2 color))
  ) [ 1 3 5 ];
  colorSchemeFile = pkgs.runCommand "${colorScheme}.colors" { } ''
    # Retain Breeze Dark's semantic colors and match the toolbar and titlebar fills.
    sed -e '/^Name\[/d' \
        -e 's/^Name=Breeze Dark$/Name=${theme.name}/' \
        -e 's/^ColorScheme=BreezeDark$/ColorScheme=${colorScheme}/' \
        -e 's/^BackgroundNormal=61,174,233$/BackgroundNormal=${rgb theme.palette.ember}/' \
        -e 's/61,174,233/${rgb theme.palette.gold}/g' \
        -e 's/29,153,243/${rgb theme.palette.link}/g' \
        -e 's/30,87,116/${rgb theme.palette.copper}/g' \
        -e 's/41,44,48/${rgb theme.palette.raised}/g' \
        -e 's/32,35,38/${rgb theme.palette.window}/g' \
        -e 's/20,22,24/${rgb theme.palette.ash}/g' \
        -e 's/29,31,34/${rgb theme.palette.window}/g' \
        -e 's/39,44,49/${rgb theme.palette.title}/g' \
        -e 's/32,36,40/${rgb theme.palette.inactive}/g' \
        -e '/^\[Colors:Header\]$/,/^$/s/^BackgroundNormal=.*/BackgroundNormal=${rgb theme.palette.title}/' \
        -e '/^\[Colors:Header\]\[Inactive\]$/,/^$/s/^BackgroundNormal=.*/BackgroundNormal=${rgb theme.palette.inactive}/' \
        ${plasmaPkgs.kdePackages.breeze}/share/color-schemes/BreezeDark.colors > "$out"
  '';
  applyDefaults = pkgs.writeShellScript "wnix-plasma-defaults" ''
    set -eu
    ${lib.optionalString theme.pillarInterface ''
      palette_marker="$XDG_CONFIG_HOME/.wnix-plasma-colors"
      current_scheme=$(${plasmaPkgs.kdePackages.kconfig}/bin/kreadconfig6 --file kdeglobals --group General --key ColorScheme)
      if [ "$current_scheme" != ${colorScheme} ] || [ ! -f "$palette_marker" ] \
        || [ "$(${pkgs.coreutils}/bin/cat "$palette_marker")" != ${colorSchemeFile} ]; then
        # Plasma skips applying a scheme when its name already matches, even if the file changed.
        if [ "$current_scheme" = ${colorScheme} ]; then
          ${plasmaPkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kdeglobals --group General --key ColorScheme --delete
        fi
        if ${workspace}/bin/plasma-apply-colorscheme ${colorScheme}; then
          printf '%s\n' ${colorSchemeFile} > "$palette_marker"
        else
          if [ "$current_scheme" = ${colorScheme} ]; then
            ${plasmaPkgs.kdePackages.kconfig}/bin/kwriteconfig6 --file kdeglobals --group General --key ColorScheme "$current_scheme"
          fi
          printf '%s\n' 'Applying the Plasma color scheme failed' >&2
        fi
      fi
    ''}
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
        printf '%s\n' ${panelLayout} > "$marker"
        exit 0
      fi
      ${pkgs.coreutils}/bin/sleep 1
    done
    printf '%s\n' "$result" >&2
    exit 1
  '';
in
pkgs.runCommand "wnix-plasma-desktop-defaults" {
  passthru = { inherit configureSession; };
} ''
  mkdir -p "$out/share/color-schemes" "$out/share/kglobalaccel" "$out/autostart"
  ${lib.concatMapStringsSep "\n" (entry: ''
    cp ${entry} "$out/share/kglobalaccel/${entry.name}"
  '') desktopFiles}

  ln -s ${colorSchemeFile} "$out/share/color-schemes/${colorScheme}.colors"

  cat > "$out/autostart/wnix-plasma-defaults.desktop" <<'EOF'
  [Desktop Entry]
  Type=Application
  Name=Plasma desktop defaults
  Exec=${applyDefaults}
  OnlyShowIn=KDE;
  NoDisplay=true
  X-KDE-autostart-phase=2
  EOF

  cat > "$out/kde-mimeapps.list" <<'EOF'
  ${lib.removeSuffix "\n" (defaults.mimeApps apps)}
  EOF
''
