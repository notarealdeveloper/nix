{ pkgs }:

let
  defaults = import ./defaults.nix;
  fileManager.desktopId = "nemo.desktop";
  settings.desktopId = "cinnamon-settings.desktop";
  apps = defaults.apps // { inherit fileManager settings; };

  appletSettings = {
    "menu@cinnamon.org/0" = {
      menu-custom = true;
      menu-icon = "nix";
    };
    "calendar@cinnamon.org/13" = {
      use-custom-format = true;
      custom-format = "%a, %b %e, %-I:%M %p";
      keyOpen = "::";
    };
    "panel-launchers@cinnamon.org/15".launcherList = map (app: apps.${app}.desktopId) defaults.panel;
    "power@cinnamon.org/power@cinnamon.org".labelinfo = "percentage";
  };
in
{
  mimeApps = ''
    [Default Applications]
    inode/directory=${fileManager.desktopId};
  '';

  dconf = {
    "org/cinnamon/desktop/background" = {
      picture-uri = "file://${defaults.wallpaper}";
      picture-options = "zoom";
      primary-color = "#3d3d38384646";
    };
    "org/cinnamon/desktop/background/slideshow".slideshow-enabled = false;
    "org/cinnamon/desktop/applications/terminal" = {
      exec = defaults.apps.terminal.command;
      exec-arg = "-e";
    };
  };

  setupApplets = pkgs.writeShellScript "setup-cinnamon-applets" ''
    exec ${pkgs.python3}/bin/python3 - ${pkgs.lib.escapeShellArg (builtins.toJSON appletSettings)} <<'PY'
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
