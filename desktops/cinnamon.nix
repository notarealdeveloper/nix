{ pkgs }:

let
  inherit (pkgs) lib;
  inherit (lib) gvariant;
  defaults = import ./defaults.nix { inherit lib; };
  appearance = import ./appearance.nix { inherit pkgs; };
  apps = defaults.appsFor {
    fileManager = "nemo";
    settings = { desktopId = "cinnamon-settings.desktop"; command = "cinnamon-settings"; };
  };

  stringArray = values:
    if values == [ ] then gvariant.mkEmptyArray gvariant.type.string else values;

  modifierNames = { Ctrl = "<Primary>"; Alt = "<Alt>"; Shift = "<Shift>"; Super = "<Super>"; };
  keyNames = {
    Backspace = "BackSpace";
    Enter = "Return";
    PageDown = "Page_Down";
    PageUp = "Page_Up";
    Space = "space";
  };
  accelerator = { key, modifiers, ... }:
    lib.concatMapStrings (modifier: modifierNames.${modifier}) modifiers
    + (keyNames.${key} or (if builtins.stringLength key == 1 then lib.toLower key else key));
  actionBindings = action: map accelerator (lib.filter (binding: binding.action == action) defaults.bindings);
  nativeBindings = actions:
    lib.mapAttrs' (action: name: lib.nameValuePair name (stringArray (actionBindings action))) (
      lib.filterAttrs (action: _: actionBindings action != [ ] || builtins.elem action defaults.disabledBindings)
        actions
    );

  workspaceBindings = action: name:
    lib.listToAttrs (map (number: lib.nameValuePair "${action}-${number}" "${name}-${number}")
      (map toString (lib.range 1 12)));
  wmBindings = {
    decrease-opacity = "decrease-opacity";
    increase-opacity = "increase-opacity";
    minimize-window = "minimize";
    show-desktop = "show-desktop";
    maximize-window = "toggle-maximized";
    close-window = "close";
    fullscreen-window = "toggle-fullscreen";
  } // workspaceBindings "switch-workspace" "switch-to-workspace"
    // workspaceBindings "move-to-workspace" "move-to-workspace";
  cinnamonWmBindings = { close = [ "<Alt>F4" "<Super>q" ]; } // nativeBindings wmBindings;
  mediaBindings = {
    screenshot-screen = "screenshot";
    screenshot-screen-copy = "screenshot-clip";
    screenshot-area = "area-screenshot";
    screenshot-area-copy = "area-screenshot-clip";
    screenshot-window = "window-screenshot";
    screenshot-window-copy = "window-screenshot-clip";
    open-home = "home";
    builtin-terminal = "terminal";
    rotation-lock = "video-rotation-lock";
    exit-session = "logout";
  };
  terminalHere = pkgs.writeShellScript "terminal-here" ''
    directory=$(get-active-window-cwd) || directory=
    if [ -d "$directory" ]; then
      cd -- "$directory"
    elif [ -d "$HOME/Desktop" ]; then
      cd -- "$HOME/Desktop"
    else
      cd -- "$HOME"
    fi
    exec ${lib.getExe pkgs.xdg-terminal-exec} --dir="$PWD"
  '';
  sessionCommands = {
    open-terminal-here = toString terminalHere;
    restart-desktop = "re cinnamon";
    restart-file-manager = if apps.file-manager.command == "nemo" then "re nemo" else null;
    restart-system-monitor =
      if lib.any (name: builtins.elem name defaults.systemMonitor.sessions) [ "cinnamon" "binnamon" ]
      then defaults.commandFor apps "restart-system-monitor"
      else null;
  };
  sharedCustomBindings = lib.imap0 (index: binding: {
    id = "custom${toString index}";
    name = if binding.action == "run my yhwh" then "Copy YHWH phrase" else binding.action;
    binding = [ (accelerator binding) ];
    inherit (binding) command;
  }) (lib.filter (binding: binding.command != null) (map (binding: binding // {
    command = sessionCommands.${binding.action} or (defaults.commandFor apps binding.action);
  }) defaults.bindings));
  keybindingPath = "org/cinnamon/desktop/keybindings";
  maximizedTerminalBinding = {
    id = "custom${toString (builtins.length sharedCustomBindings)}";
    name = "Open maximized Ghostty";
    binding = [ "<Primary><Shift>b" ];
    command = "ghostty --maximize=true";
  };
  maximizedTerminalPath = "${keybindingPath}/custom-keybindings/${maximizedTerminalBinding.id}";
  customBindings = sharedCustomBindings ++ [ maximizedTerminalBinding ];
  bindingSettings = lib.listToAttrs (map ({ id, ... }@binding:
    lib.nameValuePair "${keybindingPath}/custom-keybindings/${id}" (removeAttrs binding [ "id" ])
  ) customBindings);

  # Preserve applet instance IDs so existing spice files stay attached to their applets.
  cinnamonApplets = {
    menu = { uuid = "menu"; id = 0; };
    separator = { uuid = "separator"; id = 1; };
    tray = { uuid = "systray"; id = 3; };
    app-status = { uuid = "xapp-status"; id = 4; };
    notifications = { uuid = "notifications"; id = 5; };
    printers = { uuid = "printers"; id = 6; };
    removable-drives = { uuid = "removable-drives"; id = 7; };
    keyboard = { uuid = "keyboard"; id = 8; };
    favorites = { uuid = "favorites"; id = 9; };
    network = { uuid = "network"; id = 10; };
    sound = { uuid = "sound"; id = 11; };
    battery = { uuid = "power"; id = 12; };
    clock = { uuid = "calendar"; id = 13; };
    show-desktop = { uuid = "cornerbar"; id = 14; };
    launchers = { uuid = "panel-launchers"; id = 15; };
    task-list = { uuid = "window-list"; id = 16; };
  };
  applets = map (applet: applet // cinnamonApplets.${applet.name})
    (lib.filter (applet: builtins.hasAttr applet.name cinnamonApplets) defaults.applets);
  appletUuid = applet: "${applet.uuid}@cinnamon.org";
  enabledApplets = lib.concatMap (position:
    lib.imap0 (index: applet:
      "panel1:${position}:${toString index}:${appletUuid applet}:${toString applet.id}"
    ) (lib.filter (applet: applet.position == position) applets)
  ) [ "left" "center" "right" ];
  nextAppletId = 1 + lib.foldl' (max: applet: lib.max max applet.id) 0
    (builtins.attrValues cinnamonApplets);
  clockFormat =
    if defaults.clock.show-seconds && !(lib.hasInfix "%S" defaults.clock.format) then
      lib.replaceStrings [ "%M" ] [ "%M:%S" ] defaults.clock.format
    else
      defaults.clock.format;
  menuBindings = actionBindings "application-menu";
  appletPreferences = {
    menu = {
      menu-custom = true;
      menu-icon = defaults.panelSettings.menu-icon;
      overlay-key = if builtins.elem "application-menu" defaults.disabledBindings then "::"
        else lib.concatStringsSep "::" ([ "Super_L" "Super_R" ] ++ menuBindings);
    };
    clock = {
      use-custom-format = true;
      custom-format = clockFormat;
      keyOpen = "::";
    };
    launchers.launcherList = map (app: apps.${app}.desktopId) defaults.panel;
    battery.labelinfo = if defaults.panelSettings.battery-display == "icon" then "nothing"
      else defaults.panelSettings.battery-display;
  };
  appletSettings = lib.listToAttrs (map (applet:
    let
      uuid = appletUuid applet;
      instance = if applet.name == "battery" then uuid else toString applet.id;
    in lib.nameValuePair "${uuid}/${instance}" appletPreferences.${applet.name}
  ) (lib.filter (applet: builtins.hasAttr applet.name appletPreferences) applets));

  file = defaults.fileManager;
  toolbarHas = button: builtins.elem button file.toolbar-buttons;
  interface = with defaults.appearance; {
    font-name = interface-font;
    gtk-theme = appearance.gtk.name;
    icon-theme = appearance.icons.name;
    inherit cursor-theme;
    clock-show-seconds = defaults.clock.show-seconds;
  };
  terminal = { exec = apps.terminal.command; exec-arg = apps.terminal.execArg or "-e"; };
  privacy = { inherit (defaults.privacy) remember-recent-files; };

  dconf = {
    "desktop/ibus/general".use-system-keyboard-layout = true;
    "org/cinnamon" = {
      enabled-applets = stringArray enabledApplets;
      next-applet-id = gvariant.mkInt32 nextAppletId;
      panels-enabled = [ "1:0:${defaults.panelSettings.position}" ];
      panels-height = [ "1:${toString defaults.panelSettings.height}" ];
      # The bare CLI prints help. Alt+F2 should start the desktop application.
      run-dialog-aliases = [ "yhwh:${apps.yhwh.command} --desktop-launch" ];
    };
    "org/cinnamon/desktop/applications/terminal" = terminal;
    "org/cinnamon/desktop/background" = {
      picture-uri = "file://${defaults.wallpaper}";
      picture-options = "zoom";
      primary-color = "#3d3d38384646";
    };
    "org/cinnamon/desktop/background/slideshow".slideshow-enabled = false;
    "org/cinnamon/desktop/input-sources".xkb-options = stringArray defaults.xkbOptions;
    "org/cinnamon/desktop/interface" = interface // { gtk-im-module = "ibus"; };
    "${keybindingPath}" = {
      custom-list = map (binding: binding.id) customBindings ++ [ "__dummy__" ];
    } // nativeBindings { show-desktop-widgets = "show-desklets"; };
    "${keybindingPath}/wm" = cinnamonWmBindings;
    "${keybindingPath}/media-keys" = nativeBindings mediaBindings;
    "org/cinnamon/desktop/peripherals/keyboard" = {
      delay = gvariant.mkUint32 defaults.input.repeat-delay;
      repeat-interval = gvariant.mkUint32 defaults.input.repeat-interval;
    };
    "org/cinnamon/desktop/peripherals/touchpad" = {
      natural-scroll = defaults.input.natural-scroll;
      tap-to-click = defaults.input.tap-to-click;
    };
    "org/cinnamon/desktop/privacy" = privacy;
    "org/cinnamon/desktop/screensaver" = {
      inherit (defaults.lockScreen) allow-media-control date-format show-album-art time-format;
      default-message = defaults.lockScreen.message;
      use-custom-format = defaults.lockScreen.date-format != "" || defaults.lockScreen.time-format != "";
    };
    "org/cinnamon/desktop/sound" = { inherit (defaults.sound) allow-amplified-volume; };
    "org/cinnamon/desktop/wm/preferences".titlebar-font = defaults.appearance.titlebar-font;
    "org/cinnamon/settings-daemon/plugins/xsettings".buttons-have-icons = defaults.appearance.button-icons;
    "org/cinnamon/sounds" = {
      notification-enabled = defaults.sound.notification-sound;
      plug-enabled = defaults.sound.device-plug-sound;
      switch-enabled = defaults.sound.workspace-switch-sound;
      tile-enabled = defaults.sound.tile-snap-sound;
    };
    "org/gnome/desktop/applications/terminal" = terminal;
    "org/gnome/desktop/input-sources".xkb-options = stringArray defaults.xkbOptions;
    "org/gnome/desktop/interface" = interface // {
      document-font-name = defaults.appearance.document-font;
      monospace-font-name = defaults.appearance.monospace-font;
    } // lib.optionalAttrs appearance.pillarInterface {
      color-scheme = "default";
    };
    "org/gnome/desktop/privacy" = privacy;
    "org/gnome/desktop/wm/preferences" = {
      titlebar-font = defaults.appearance.titlebar-font;
      titlebar-uses-system-font = false;
    };
    "org/gnome/gedit/preferences/editor" = {
      editor-font = defaults.editor.font;
      use-default-font = defaults.editor.font == "";
      insert-spaces = defaults.editor.indent-with-spaces;
      style-scheme-for-light-theme-variant = defaults.editor.color-scheme;
      tabs-size = gvariant.mkUint32 defaults.editor.tab-width;
      wrap-last-split-mode = defaults.editor.wrap-style;
    };
    "org/nemo/desktop" = {
      font = file.desktop-font;
      volumes-visible = file.desktop-volumes;
    };
    "org/nemo/list-view" = {
      default-zoom-level = file.list-zoom;
      enable-folder-expansion = file.expand-folders;
    };
    "org/nemo/preferences" = {
      default-folder-viewer = if file.view == "icons" then "icon-view" else "${file.view}-view";
      executable-text-activation = file.open-executable-text;
      show-full-path-titles = file.full-path-titles;
      show-home-icon-toolbar = toolbarHas "home";
      show-new-folder-icon-toolbar = toolbarHas "new-folder";
      show-open-in-terminal-toolbar = toolbarHas "open-terminal";
      show-reload-icon-toolbar = toolbarHas "reload";
      show-show-thumbnails-toolbar = toolbarHas "toggle-thumbnails";
      show-directory-item-counts = file.folder-item-counts;
      show-image-thumbnails = file.thumbnails;
      show-location-entry = file.location-entry;
      show-hidden-files = file.show-hidden;
    };
    "org/nemo/window-state" = {
      maximized = file.maximized;
      sidebar-bookmark-breakpoint = gvariant.mkInt32 file.sidebar-bookmark-breakpoint;
      start-with-sidebar = file.sidebar;
    };
  } // lib.optionalAttrs (defaults.editor.color-scheme == "classic") {
    "org/gnome/gedit/preferences/ui".theme-variant = "light";
  } // lib.optionalAttrs appearance.pillarInterface {
    "org/cinnamon/theme".name = appearance.gtk.name;
    "org/x/apps/portal".color-scheme = "default";
  } // bindingSettings;

  gnomeTerminalIni = pkgs.writeText "gnome-terminal-preferences.ini" (lib.generators.toDconfINI {
    "/" = with defaults.terminal; {
      inherit audible-bell bold-is-bright cursor-shape font;
      background-color = background;
      bold-color-same-as-fg = bold-uses-foreground;
      cursor-blink-mode = if cursor-blinks then "on" else "off";
      default-size-columns = gvariant.mkInt32 columns;
      foreground-color = foreground;
      use-system-font = font == "";
      use-theme-colors = theme-colors;
      visible-name = profile-name;
    };
  });
in
{
  inherit dconf;

  binnamonDconf = lib.recursiveUpdate dconf {
    "${maximizedTerminalPath}".binding = stringArray [ ];
    "org/cinnamon/desktop/wm/preferences" = {
      num-workspaces = gvariant.mkInt32 4;
      theme = "Mint-Y";
    };
  } // lib.optionalAttrs (!appearance.pillarInterface) {
    "org/cinnamon/theme".name = "Mint-Y-Dark-Aqua";
  };
  # Benammon handles this chord in its workspace, above the shared user settings.
  binnamonDconfLocks = [ "/${maximizedTerminalPath}/binding" ];

  mimeApps = defaults.mimeApps apps;

  setupDconf = pkgs.writeShellScript "setup-gnome-terminal-profile" ''
    set -eu
    if command -v gnome-terminal >/dev/null && profile=$(${pkgs.glib}/bin/gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null); then
      profile=$(printf '%s' "$profile" | ${pkgs.coreutils}/bin/tr -d "'")
      if [[ "$profile" =~ ^[[:xdigit:]-]+$ ]]; then
        ${lib.getExe pkgs.dconf} load "/org/gnome/terminal/legacy/profiles:/:$profile/" < ${gnomeTerminalIni}
      fi
    fi
  '';

  setupApplets = pkgs.writeShellScript "setup-cinnamon-applets" ''
    exec ${pkgs.python3}/bin/python3 - ${lib.escapeShellArg (builtins.toJSON appletSettings)} <<'PY'
    import json
    import os
    from pathlib import Path
    import subprocess
    import sys
    from tempfile import NamedTemporaryFile

    home = Path.home()
    config = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    current = config / "cinnamon" / "spices"
    legacy = home / ".cinnamon" / "configs"
    desktop = os.environ.get("XDG_CURRENT_DESKTOP", "").split(":")

    for applet, values in json.loads(sys.argv[1]).items():
        relative = Path(f"{applet}.json")
        path = current / relative
        if not path.exists() and (legacy / relative).is_file():
            path = legacy / relative

        try:
            data = json.loads(path.read_text())
        except FileNotFoundError:
            # The applet upgrades this seed from its own schema on first login.
            data = {}

        changes = {
            key: value for key, value in values.items()
            if data.get(key, {}).get("value") != value
        }
        if not changes:
            continue

        for key, value in changes.items():
            data.setdefault(key, {})["value"] = value

        path.parent.mkdir(parents=True, exist_ok=True)
        with NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as output:
            json.dump(data, output, indent=4)
            output.write("\n")
        os.replace(output.name, path)

        if "X-Cinnamon" in desktop:
            uuid, instance = applet.split("/", 1)
            key, value = next(iter(changes.items()))
            subprocess.run([
                "${pkgs.glib}/bin/gdbus", "call", "--session", "--timeout", "2",
                "--dest", "org.Cinnamon", "--object-path", "/org/Cinnamon",
                "--method", "org.Cinnamon.updateSetting", uuid, instance,
                key, json.dumps(value),
            ], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    PY
  '';
}
