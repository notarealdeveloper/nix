{ pkgs }:

let
  inherit (pkgs) lib;
  defaults = import ./defaults.nix { inherit lib; };
  name = "Pillar of Fire";
  id = "PillarOfFire";
  source = builtins.path {
    name = "pillar-of-fire-theme-sources";
    path = ../etc/themes + "/${name}";
  };
  iconSource = ../etc/icons/PillarOfFire;
  palette = import (source + "/palette.nix");
  pillarInterface = defaults.appearance.interface-theme == name;
  pillarIcons = defaults.appearance.icon-theme == name;
  iconThemeName = if pillarIcons then id else defaults.appearance.icon-theme;

  replacements = colors: lib.concatStringsSep " \\\n      " (lib.mapAttrsToList (old: new:
    "--replace-fail ${lib.escapeShellArg old} ${lib.escapeShellArg new}"
  ) colors);
  sassPalette = pkgs.writeText "pillar-of-fire-palette.scss" (lib.concatStringsSep "\n"
    (lib.mapAttrsToList (key: value: "$pillar-${key}: ${value};") palette) + "\n");
  mint = "${pkgs.mint-themes.src}/src/Mint-Y";

  gtkPackage = pkgs.runCommand "pillar-of-fire-gtk-theme" {
    nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.libsass p.pillow ])) pkgs.librsvg ];
  } ''
    theme="$out/share/themes/${name}"
    mkdir -p "$theme"
    substitute ${source}/index.theme "$theme/index.theme" --replace-fail \
      ${lib.escapeShellArg "IconTheme=${id}"} ${lib.escapeShellArg "IconTheme=${iconThemeName}"}

    # Keep Mint-Y's widget and app-specific rules, and compile its dark variant
    # with the Pillar of Fire palette before adding the header and focus styling.
    for version in 3 4; do
      part="gtk-$version.0"
      cp -r --no-preserve=mode "${mint}/$part/sass" "$part"
      mkdir "$theme/$part"
      cp -r --no-preserve=mode "${mint}/$part/assets" "$theme/$part/assets"
      substituteInPlace "$part/_colors.scss" \
        ${replacements {
          "#333339" = palette.ash;
          "#DADADA" = palette.parchment;
          "#222226" = palette.raised;
          "lighten($header_bg, 5%)" = palette.window;
          "lighten($base_color, 2%)" = palette.raised;
          "#373737" = palette.copper;
          "#353535" = palette.title;
          "#35A854" = palette.ember;
          "#5294E2" = palette.link;
        }}
      {
        cat ${sassPalette}
        printf '$gtk-major: %s;\n' "$version"
        cat "$part/gtk-dark.scss"
        printf '\n'
        cat ${source}/gtk.scss
      } > "$part/pillar.scss"
      pysassc "$part/pillar.scss" "$theme/$part/gtk.css"
      ln -s gtk.css "$theme/$part/gtk-dark.css"
    done

    cp -r --no-preserve=mode ${pkgs.mint-themes}/share/themes/Mint-Y-Dark/gtk-2.0 "$theme/"
    substituteInPlace "$theme/gtk-2.0/gtkrc" \
      ${replacements {
        "#333338" = palette.ash;
        "#DADADA" = palette.parchment;
        "#D3D3D3" = palette.parchment;
        "#2e2e33" = palette.window;
        "#333339" = palette.raised;
        "#353535" = palette.raised;
        "#35a854" = palette.ember;
        "#5294E2" = palette.link;
      }}
    python3 ${./recolor-gtk-assets.py} '${palette.gold}' "$theme"/gtk-{2,3,4}.0/assets

    cp -r --no-preserve=mode "${mint}/cinnamon/sass" cinnamon
    mkdir "$theme/cinnamon"
    cp -r --no-preserve=mode "${mint}/cinnamon/"{common-assets,dark-assets} "$theme/cinnamon/"
    find "$theme/cinnamon" -name '*.svg' -exec sed -i 's/#35a854/${palette.gold}/gi' {} +
    substituteInPlace cinnamon/_colors.scss \
      ${replacements {
        "#222226" = palette.window;
        "#303030" = palette.title;
        "#35a854" = palette.ember;
        "#e1e1e1" = palette.parchment;
      }}
    cat ${sassPalette} cinnamon/cinnamon-dark.scss ${source}/cinnamon.scss > cinnamon/pillar.scss
    pysassc cinnamon/pillar.scss "$theme/cinnamon/cinnamon.css"

    rsvg-convert ${source}/preview.svg > "$theme/cinnamon/thumbnail.png"
    cp "$theme/cinnamon/thumbnail.png" "$theme/gtk-3.0/thumbnail.png"

    install -Dm644 ${pkgs.writeText "pillar-of-fire.styles" (builtins.toJSON {
      styles = [{
        inherit name;
        mixed = [{
          inherit name;
          gtk = name;
          cinnamon = name;
          icons = iconThemeName;
          cursor = defaults.appearance.cursor-theme;
          color = palette.gold;
          color2 = palette.ember;
        }];
      }];
    })} "$out/share/cinnamon/styles.d/pillar-of-fire.styles"
  '';

  iconFallbacks = with pkgs; [
    numix-icon-theme-circle
    numix-icon-theme
    adwaita-icon-theme
    adwaita-icon-theme-legacy
    kdePackages.breeze-icons
    hicolor-icon-theme
  ];
  iconPackage = pkgs.runCommand "pillar-of-fire-icon-theme" {
    nativeBuildInputs = [ pkgs.python3 pkgs.gtk3 ];
  } ''
    theme="$out/share/icons/${id}"
    install -Dm644 ${iconSource}/index.theme "$theme/index.theme"
    python3 ${./build-icon-theme.py} ${iconSource} "$theme"
    gtk-update-icon-cache "$theme"
    mkdir -p "$out/nix-support"
    printf '%s\n' '${toString iconFallbacks}' > "$out/nix-support/propagated-user-env-packages"
  '';
in
{
  inherit id name palette pillarInterface;
  packages = [ gtkPackage iconPackage ];
  gtk = {
    name = defaults.appearance.interface-theme;
    package = if pillarInterface then gtkPackage else pkgs.mint-themes;
  };
  icons = {
    name = iconThemeName;
    package = if pillarIcons then iconPackage else pkgs.numix-icon-theme-circle;
  };
}
