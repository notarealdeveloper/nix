{ lib, pkgs }:

let
  defaults = import ./defaults.nix { inherit lib; };
  copy = pkgs.writeShellScript "wnix-yhwh-copy" (builtins.readFile ../reference/setup/bin/copy-yhwh);
  bindings = builtins.filter (binding: binding.action == "run my yhwh") defaults.bindings;
  paths = map (binding: lib.concatStringsSep "/" (map lib.toLower (
    builtins.filter (modifier: builtins.elem modifier binding.modifiers)
      [ "Ctrl" "Alt" "Shift" "Super" ] ++ [ binding.key ]
  ))) bindings;
in
pkgs.writeShellScriptBin "setup-yhwh-keys" ''
    set -euo pipefail
    export PATH=${lib.makeBinPath (with pkgs; [ coreutils findutils ])}:$PATH
    keys="''${YHWH_CONFIG_HOME:-''${XDG_CONFIG_HOME:-"$HOME/.config"}/yhwh}/etc/keys"
    legacy="$HOME/src/personal/bin/copy-yhwh"
    wanted=(${lib.escapeShellArgs paths})
    if [[ -d "$keys" ]]; then
      while IFS= read -r -d "" link; do
        for path in "''${wanted[@]}"; do
          if [[ "$link" == "$keys/$path" ]]; then
            continue 2
          fi
        done
        rm -- "$link"
      done < <(find "$keys" -type l \( -lname '/nix/store/*-wnix-yhwh-copy' -o -lname "$legacy" \) -print0)
    fi
    for path in "''${wanted[@]}"; do
      link="$keys/$path"
      mkdir -p -- "$(dirname -- "$link")"
      target=$(readlink -- "$link" || :)
      case "$target" in
        "") [[ ! -e "$link" && ! -L "$link" ]] || continue ;;
        "$legacy"|/nix/store/*-wnix-yhwh-copy) ;;
        *) continue ;;
      esac
      ln -sfnT -- ${copy} "$link"
    done
''
