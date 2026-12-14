{ lib }:

let
  inherit (builtins) readFile;
  inherit (lib) concatMapStringsSep filter hasPrefix nameValuePair splitString trim;

  lines = path: filter (line: line != "" && !hasPrefix "#" line)
    (map trim (splitString "\n" (readFile path)));

  assignment = path: line:
    let pair = builtins.match "([^=]+)=(.*)" line;
    in if pair == null then throw "${toString path}: expected name = value in ${line}"
    else nameValuePair (trim (builtins.elemAt pair 0)) (trim (builtins.elemAt pair 1));

  unique = what: names:
    if lib.length (lib.unique names) == lib.length names then true
    else throw "Duplicate ${what} in etc";

  settings = path:
    let entries = map (assignment path) (lines path);
    in assert unique (baseNameOf path + " setting") (map (entry: entry.name) entries);
    builtins.listToAttrs entries;

  words = value: filter (word: word != "") (splitString " " value);
  boolean = name: value:
    if value == "true" then true
    else if value == "false" then false
    else throw "${name}: expected true or false";
  number = name: value:
    if builtins.match "(0|[1-9][0-9]*)([.][0-9]+)?" value != null
    then builtins.fromJSON value
    else throw "${name}: expected a non-negative number";
  integer = name: value:
    if builtins.match "(0|[1-9][0-9]*)" value != null
    then builtins.fromJSON value
    else throw "${name}: expected a non-negative integer";
  choice = name: choices: value:
    if builtins.elem value choices then value
    else throw "${name}: expected one of ${lib.concatStringsSep ", " choices}";
  typed = values: converters:
    values // lib.mapAttrs (name: convert: convert name values.${name}) converters;

  app = name: command: desktopId: icon: { inherit name command desktopId icon; };
  knownApps = {
    chrome = app "Google Chrome" "google-chrome-stable" "google-chrome.desktop" "google-chrome";
    firefox = app "Firefox" "firefox" "firefox.desktop" "firefox";
    ghostty = app "Ghostty" "ghostty" "com.mitchellh.ghostty.desktop" "com.mitchellh.ghostty";
    gnome-terminal = app "GNOME Terminal" "gnome-terminal" "org.gnome.Terminal.desktop" "org.gnome.Terminal";
    konsole = app "Konsole" "konsole" "org.kde.konsole.desktop" "org.kde.konsole";
    nemo = app "Nemo" "nemo" "nemo.desktop" "system-file-manager";
    dolphin = app "Dolphin" "dolphin" "org.kde.dolphin.desktop" "system-file-manager";
    thunar = app "Thunar" "thunar" "thunar.desktop" "org.xfce.thunar";
    vim = app "Vim" "vim" "vim.desktop" "gvim";
    gedit = app "gedit" "gedit" "org.gnome.gedit.desktop" "org.gnome.gedit";
    obsidian = app "Obsidian" "obsidian" "md.obsidian.Obsidian.desktop" "obsidian";
    yhwh = app "YHWH" "yhwh-desktop" "yhwh.desktop" "yhwh";
  };

  appSettings = settings ../etc/default-apps;
  declaredApps = lib.mapAttrs' (key: value:
    let
      id = lib.removePrefix "app." key;
      fields = words value;
      command = builtins.elemAt fields 0;
      desktopId = builtins.elemAt fields 1;
    in
    nameValuePair id (
      if lib.length fields != 2
        || builtins.match "[a-zA-Z0-9_./+-]+" command == null
        || builtins.match "[a-zA-Z0-9_.+-]+[.]desktop" desktopId == null
      then throw "etc/default-apps: ${key} requires a command and a .desktop ID"
      else app id command desktopId (lib.removeSuffix ".desktop" desktopId)
    )
  ) (lib.filterAttrs (key: _: hasPrefix "app." key) appSettings);

  catalog = knownApps // declaredApps;
  findApp = id: catalog.${id} or (throw "Unknown app ${id}, see etc/default-apps");
  selectedApps = lib.genAttrs [ "browser" "terminal" "terminal-fallback" "editor" "graphical-editor" ]
    (role: findApp appSettings.${role});
  apps = catalog // selectedApps;
  appsFor = { fileManager, settings }:
    apps // {
      file-manager = findApp (if appSettings.file-manager == "native" then fileManager else appSettings.file-manager);
      inherit settings;
    };

  keyRows = map (assignment ../etc/keybindings) (lines ../etc/keybindings);
  parseBinding = { name, value }:
    let
      parts = splitString "+" name;
      modifiers = lib.init parts;
      key = lib.last parts;
    in
    assert lib.assertMsg (value != "" && builtins.match "[a-zA-Z0-9_]+" key != null
      && lib.all (modifier: builtins.elem modifier [ "Ctrl" "Alt" "Shift" "Super" ]) modifiers)
      "etc/keybindings: invalid shortcut ${name} = ${value}";
    assert unique "modifier in ${name}" modifiers;
    { chord = name; inherit modifiers key; action = value; };
  bindingKey = item: lib.concatStringsSep "+"
    (lib.sort builtins.lessThan item.modifiers ++ [ (lib.toLower item.key) ]);
  bindings = map parseBinding (filter (entry: entry.name != "none") keyRows);

  panel = lines ../etc/panel/launchers;
  applets = map (line:
    let parts = words line;
    in if lib.length parts == 2 && builtins.elem (lib.head parts) [ "left" "center" "right" ]
    then { position = lib.head parts; name = lib.last parts; }
    else throw "etc/panel/applets: expected left, center or right followed by an applet name in ${line}"
  ) (lines ../etc/panel/applets);

  browserMimeTypes = [
    "text/html"
    "application/xhtml+xml"
    "x-scheme-handler/http"
    "x-scheme-handler/https"
  ];
  mimeApplications = selected: lib.genAttrs browserMimeTypes (_: selected.browser.desktopId) // {
    "text/plain" = selected.graphical-editor.desktopId;
  } // lib.optionalAttrs (selected ? file-manager) {
    "inode/directory" = selected.file-manager.desktopId;
  };

  systemMonitor = typed (settings ../etc/system-monitor) {
    enabled = boolean;
    program = name: choice name [ "conky" ];
    sessions = name: value: map (choice name [ "cinnamon" "yhwh-cinnamon" "kde" "hyprland" ]) (words value);
    position = name: choice name [ "top-left" "top-right" "bottom-left" "bottom-right" ];
    margin-horizontal = integer;
    margin-vertical = integer;
    width = integer;
    interval = number;
  };
  input = typed (settings ../etc/input) {
    caps-lock = name: choice name [ "escape" "default" ];
    compose-key = name: choice name [ "right-alt" "none" ];
    natural-scroll = boolean;
    tap-to-click = boolean;
    repeat-delay = integer;
    repeat-interval = integer;
  };
  appearance = typed (settings ../etc/appearance) { button-icons = boolean; };

  launch = selected: action:
    let
      terminal = selected.terminal.command;
      fallback = selected.terminal-fallback.command;
      command = role: lib.escapeShellArg selected.${role}.command;
      commands = {
        open-browser = command "browser";
        open-terminal =
          if terminal == fallback then command "terminal" else
          "sh -c " + lib.escapeShellArg
            "if command -v ${command "terminal"} >/dev/null 2>&1; then exec ${command "terminal"} \"$@\"; fi; exec ${command "terminal-fallback"} \"$@\"" + " terminal";
        open-file-manager = command "file-manager";
        open-maximized-ghostty = "ghostty --maximize=true";
        open-obsidian = command "obsidian";
        open-settings = command "settings";
      };
    in
    if hasPrefix "run " action then lib.removePrefix "run " action
    else if hasPrefix "open-browser " action then commands.open-browser + " " + lib.escapeShellArg (lib.removePrefix "open-browser " action)
    else if action == "restart-system-monitor" && systemMonitor.enabled then "wnix-conky restart"
    else commands.${action} or null;
in
{
  inherit apps appsFor appSettings browserMimeTypes mimeApplications systemMonitor input appearance;
  homeDirectories = home: lib.mapAttrs (_: path:
    if path == "~" then home
    else if hasPrefix "~/" path then "${home}/${lib.removePrefix "~/" path}"
    else path
  ) (settings ../etc/user-dirs);
  wallpaper = ../. + "/${appearance.wallpaper}";
  panel = assert unique "panel launcher" panel; panel;
  applets = assert unique "panel applet" (map (item: item.name) applets); applets;
  panelSettings = typed (settings ../etc/panel/layout) {
    position = name: choice name [ "top" "bottom" "left" "right" ];
    height = integer;
    battery-display = name: choice name [ "percentage" "icon" ];
  };
  clock = typed (settings ../etc/panel/clock) { show-seconds = boolean; };
  lockScreen = typed (settings ../etc/lock-screen) {
    allow-media-control = boolean;
    show-album-art = boolean;
  };
  sound = typed (settings ../etc/sound) (lib.genAttrs [
    "allow-amplified-volume" "notification-sound" "device-plug-sound"
    "workspace-switch-sound" "tile-snap-sound"
  ] (_: boolean));
  privacy = typed (settings ../etc/privacy) { remember-recent-files = boolean; };
  editor = typed (settings ../etc/editor) {
    indent-with-spaces = boolean;
    tab-width = integer;
  };
  terminal = typed (settings ../etc/terminal) ((lib.genAttrs [
    "audible-bell" "theme-colors" "bold-uses-foreground" "bold-is-bright" "cursor-blinks"
  ] (_: boolean)) // { columns = integer; });

  sessionVariables = {
    BROWSER = selectedApps.browser.command;
    TERMINAL = selectedApps.terminal.command;
    TERMINAL_FALLBACK = selectedApps.terminal-fallback.command;
    EDITOR = selectedApps.editor.command;
    VISUAL = selectedApps.editor.command;
    GEDITOR = selectedApps.graphical-editor.command;
  };
  commandFor = launch;
  inherit parseBinding bindingKey;
  bindings = assert unique "shortcut" (map bindingKey bindings); bindings;
  disabledBindings = map (entry: entry.value) (filter (entry: entry.name == "none") keyRows);

  fileManager = typed (settings ../etc/file-manager) {
    view = name: choice name [ "list" "icons" "compact" ];
    list-zoom = name: choice name [ "smallest" "smaller" "small" "standard" "large" "larger" "largest" ];
    expand-folders = boolean;
    full-path-titles = boolean;
    location-entry = boolean;
    maximized = boolean;
    sidebar = boolean;
    sidebar-bookmark-breakpoint = integer;
    show-hidden = boolean;
    desktop-volumes = boolean;
    toolbar-buttons = _: words;
  };

  xkbOptions = lib.optional (input.caps-lock == "escape") "caps:escape"
    ++ lib.optional (input.compose-key == "right-alt") "compose:ralt";
  mimeApps = selected: "[Default Applications]\n"
    + concatMapStringsSep "" (mime: "${mime}=${(mimeApplications selected).${mime}};\n")
      (builtins.attrNames (mimeApplications selected));
}
