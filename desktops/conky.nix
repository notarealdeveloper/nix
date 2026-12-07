{ lib, pkgs }:

let
  defaults = import ./defaults.nix { inherit lib; };
  prefs = defaults.systemMonitor;
  enable = prefs.enabled && prefs.sessions != [ ];
  hostMargins = lib.mapAttrs' (key: value:
    lib.nameValuePair (lib.removePrefix "margin-vertical." key)
      (if builtins.match "[0-9]+" value != null then value
       else throw "etc/system-monitor: ${key} must be an integer")
  ) (lib.filterAttrs (key: _: lib.hasPrefix "margin-vertical." key) prefs);
  alignment = builtins.replaceStrings [ "-" ] [ "_" ] prefs.position;
  config = pkgs.replaceVars ./conky.lua {
    inherit alignment;
    gapX = toString prefs.margin-horizontal;
    width = toString prefs.width;
    interval = toString prefs.interval;
  };

  package = pkgs.writeShellScriptBin "wnix-conky" ''
      set -euo pipefail
      export PATH=${lib.makeBinPath (with pkgs; [ coreutils util-linux procps iproute2 gawk ])}:$PATH
      session="''${XDG_SESSION_DESKTOP:-''${DESKTOP_SESSION:-}}"
      case "$session" in
        binnamon-session) session=binnamon ;;
        X-Cinnamon|x-cinnamon) session=cinnamon ;;
        plasma|plasma-x11) session=kde ;;
      esac
      case " ${lib.concatStringsSep " " prefs.sessions} " in
        *" $session "*) ;;
        *) exit 0 ;;
      esac

      if [[ -n "''${WAYLAND_DISPLAY:-}" ]]; then
        export WNIX_CONKY_BACKEND=wayland
        display=$WAYLAND_DISPLAY
      elif [[ -n "''${DISPLAY:-}" ]]; then
        export WNIX_CONKY_BACKEND=x11
        display=$DISPLAY
      else
        exit 0
      fi

      export WNIX_CONKY_GAP_Y=${toString prefs.margin-vertical}
      case "$(hostname -s)" in
        ${lib.concatStringsSep "\n" (lib.mapAttrsToList (host: margin:
          "${lib.escapeShellArg host}) WNIX_CONKY_GAP_Y=${margin} ;;"
        ) hostMargins)}
      esac

      # Use the default route, which also works on machines without a wireless card.
      WNIX_CONKY_NETDEV=$(ip route show default | awk 'NR == 1 {
        for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); break }
      }')
      export WNIX_CONKY_NETDEV

      runtime="''${XDG_RUNTIME_DIR:?}/wnix-conky"
      mkdir -p "$runtime"
      display="''${display//[^a-zA-Z0-9_.-]/_}"
      config="$runtime/$display.conf"
      if [[ "$(readlink "$config" || true)" != ${config} ]]; then
        ln -sfn ${config} "$config"
      fi

      wait=0
      if [[ "''${1:-}" = restart ]]; then
        wait=3
        while read -r pid; do
          if mapfile -d "" -t args < "/proc/$pid/cmdline" 2>/dev/null \
            && [[ "''${args[1]:-}" = -c && "''${args[2]:-}" = "$config" ]]; then
            kill "$pid" 2>/dev/null || true
          fi
        done < <(pgrep -u "$UID" -x conky)
      fi

      exec flock --no-fork --timeout "$wait" "$runtime/$display.lock" ${lib.getExe pkgs.conky} -c "$config"
  '';
in
{
  inherit enable package;
  desktopEntry = ''
    [Desktop Entry]
    Type=Application
    Name=Conky
    Exec=${lib.getExe package}
    NoDisplay=true
    NotShowIn=Hyprland;
  '';
}
