######################
### home/jason.nix ###
######################

{ pkgs
, lib
, config
, desktop ? true
, private ? true
, ...
}:

let
  user = "jason";
  name = "Jason Wilkes";
  email = "notarealdeveloper@gmail.com";

  src = import ./src.nix { inherit config; };
  inherit (src) nix exec personal lord root;
  inherit (src) secret legacy;

  link = config.lib.file.mkOutOfStoreSymlink;
  desktopDefaults = import ../desktops/defaults.nix { inherit lib; };
  appearance = import ../desktops/appearance.nix { inherit pkgs; };
  cinnamon = import ../desktops/cinnamon.nix { inherit pkgs; };
  conky = import ../desktops/conky.nix { inherit lib pkgs; };
  yhwhKeys = import ../desktops/yhwh-keys.nix { inherit lib pkgs; };

  notoSansFallbacks = [
    "Noto Sans Hebrew"
    "Noto Sans Arabic"
    "Noto Sans Syriac"
    "Noto Sans Samaritan"
    "Noto Sans Mandaic"

    "Noto Sans Phoenician"
    "Noto Sans Imperial Aramaic"
    "Noto Sans Nabataean"
    "Noto Sans Palmyrene"
    "Noto Sans Hatran"
    "Noto Sans Old North Arabian"
    "Noto Sans Old South Arabian"
    "Noto Sans Ugaritic"

    "Noto Sans Old Persian"
    "Noto Sans Avestan"
    "Noto Sans Inscriptional Pahlavi"
    "Noto Sans Inscriptional Parthian"
    "Noto Sans Psalter Pahlavi"
    "Noto Sans Manichaean"

    "Noto Sans Old Italic"
    "Noto Sans Gothic"
    "Noto Sans Runic"
    "Noto Sans Coptic"

    "Noto Sans Linear A"
    "Noto Sans Linear B"
    "Noto Sans Cypriot"
    "Noto Sans Cypro Minoan"

    "Noto Sans Cuneiform"
    "Noto Sans Egyptian Hieroglyphs"
    "Noto Sans Anatolian Hieroglyphs"

    "Noto Sans Symbols"
    "Noto Sans Symbols 2"
    "Noto Color Emoji"
  ];

  notoSerifFallbacks = [
    "Noto Serif Hebrew"
    "Noto Serif Georgian"
    "Noto Serif Tibetan"
    "Noto Serif Old Uyghur"
  ] ++ notoSansFallbacks;

  xmlFamilies = families:
    lib.concatMapStringsSep "\n"
      (f: "            <family>${f}</family>")
      families;

in {
  imports = [ ../desktops/user-dirs.nix ];


  home.username = user;
  home.homeDirectory = "/home/${user}";
  news.display = "silent";

  # ~/.config/git
  programs.git = {
    enable = true;
    settings = {
      user.name = name;
      user.email = email;
      init.defaultBranch = "master";
      pull.rebase = true;
    };
  };

  # ~/.config/gh
  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = true;
  };

  # Base packages
  home.packages = with pkgs; [
    git
  ] ++ lib.optionals desktop [
    dconf
    inotify-tools
  ];

  # Desktop theming (conditional)
  gtk = lib.mkIf desktop {
    enable = true;
    theme = appearance.gtk;
    iconTheme = appearance.icons;
    colorScheme = if appearance.pillarInterface then "dark" else null;
    gtk4.theme = if appearance.pillarInterface then { inherit (appearance.gtk) name; } else null;
  };
  dconf.settings = lib.mkIf desktop cinnamon.dconf;

  home.activation = {

    # git clone public repos
    clonePublic = lib.hm.dag.entryAfter ["writeBoundary" "installPackages"] ''

      export PATH="${pkgs.git}/bin:$PATH"
      export GIT_TERMINAL_PROMPT=0
      mkdir -p "${config.home.homeDirectory}/src"

      if [ ! -d "${nix.dst}" ]; then
        git clone "${nix.src}" "${nix.dst}"
      fi

      if [ ! -d "${lord.dst}" ]; then
        git clone "${lord.src}" "${lord.dst}"
      fi

      if [ ! -d "${exec.dst}" ]; then
        git clone "${exec.src}" "${exec.dst}"
      fi

      if [ ! -d "${personal.dst}" ]; then
        git clone "${personal.src}" "${personal.dst}"
      fi

      if [ ! -d "${root.dst}" ] && [ ! -L "${root.dst}" ]; then
        git clone "${root.src}" "${root.dst}"
      fi
    '';

    # git clone private repos (conditional)
    # Authentication failures must not prevent public desktop settings applying.
    clonePrivate = lib.mkIf private (lib.hm.dag.entryAfter
      (["clonePublic" "linkGeneration"] ++ lib.optionals desktop ["setupCinnamon" "setupGimp"]) ''

      export PATH="${pkgs.git}/bin:${pkgs.gh}/bin:$PATH"
      export GIT_TERMINAL_PROMPT=0
      mkdir -p "${config.home.homeDirectory}/src"

      if [ ! -d "${secret.dst}" ]; then
        git clone "${secret.src}" "${secret.dst}"
      fi

      if [ ! -d "${legacy.dst}" ]; then
        git clone "${legacy.src}" "${legacy.dst}"
      fi

    '');

    # desktop setup
    setupGnomeTerminal = lib.mkIf desktop (lib.hm.dag.entryAfter ["linkGeneration"] ''
      export PATH="${config.home.path}/bin:$PATH"
      ${pkgs.dbus}/bin/dbus-run-session --dbus-daemon=${pkgs.dbus}/bin/dbus-daemon -- ${cinnamon.setupDconf}
    '');

    setupCinnamon = lib.mkIf desktop (lib.hm.dag.entryAfter ["dconfSettings" "setupGnomeTerminal"] ''
      ${cinnamon.setupApplets}
      ${lib.getExe yhwhKeys}
    '');

    setupGimp = lib.mkIf desktop (lib.hm.dag.entryAfter ["clonePublic"] ''
      for dir in "$HOME"/.config/GIMP/*/; do
        if [ -d "$dir" ]; then
          ln -sfn "${exec.dst}/etc/gimp/shortcutsrc" "$dir/shortcutsrc"
        fi
      done
    '');

  };

  home.file = lib.mkMerge [
    {
      # symlinks from exec
      ".vimrc".source     = link "${exec.dst}/etc/vimrc";
      ".face".source      = link "${exec.dst}/etc/dot-face";

      # ipython startup file
      ".ipython/profile_default/startup/00-pyrc.py".source = link "${exec.dst}/bin/pyrc";

      # symlinks from personal
      # ".xprofile".text    = ''setxkbmap -option caps:escape'';
      # ".profile".source   = link "${personal.dst}/etc/profile";
      # ".profile".source   = lib.mkDefault (link "${personal.dst}/etc/profile");
      ".profile".source         = lib.mkForce (link "${personal.dst}/etc/profile");
      ".XCompose".source        = lib.mkForce (link "${personal.dst}/etc/XCompose");
      ".tmux.conf".source       = lib.mkForce (link "${personal.dst}/etc/tmux.conf");
      ".tmux.conf.local".source = lib.mkForce (link "${personal.dst}/etc/tmux.conf.local");
      "Templates" = lib.mkIf (!desktop) {
        source = link "${personal.dst}/etc/Templates";
      };

      ".hotdogrc".text = ''This is not a config file'';

      ".config/fontconfig/conf.d/50-noto.conf".text = ''
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>

  <alias>
    <family>serif</family>
    <prefer>
${xmlFamilies ([ "Noto Serif" ] ++ notoSerifFallbacks)}
    </prefer>
  </alias>

  <alias>
    <family>sans-serif</family>
    <prefer>
${xmlFamilies ([ "Noto Sans" ] ++ notoSansFallbacks)}
    </prefer>
  </alias>

  <alias>
    <family>monospace</family>
    <prefer>
${xmlFamilies ([ "Noto Sans Mono" ] ++ notoSansFallbacks)}
    </prefer>
  </alias>

  <alias>
    <family>Monospace</family>
    <prefer>
${xmlFamilies ([ "Noto Sans Mono" ] ++ notoSansFallbacks)}
    </prefer>
  </alias>

</fontconfig>
      '';
    }

    # Desktop-specific files (conditional)
    (lib.mkIf desktop {
      # ~/.local/share/icons
      ".local/share/icons/Numix-Circle/scalable/apps/obsidian.png".source = ./icons/obsidian.png;

      # ~/.local/share/applications
      ".local/share/applications/chatgpt.desktop".text = ''
        [Desktop Entry]
        Name=ChatGPT
        Comment=ChatGPT by OpenAI
        Exec=${lib.getExe pkgs.llm-agents.chatgpt} %U
        Icon=${if appearance.icons.name == appearance.id then "chatgpt" else "${pkgs.llm-agents.chatgpt}/share/pixmaps/chatgpt.png"}
        Type=Application
        Terminal=false
        StartupNotify=true
        Categories=Utility;
      '';

      ".local/share/applications/md.obsidian.Obsidian.desktop".text = ''
        [Desktop Entry]
        Categories=Office
        Comment=Knowledge base
        Exec=obsidian %u
        Icon=${if appearance.icons.name == appearance.id then "obsidian" else "${config.home.homeDirectory}/.local/share/icons/Numix-Circle/scalable/apps/obsidian.png"}
        MimeType=x-scheme-handler/obsidian
        Name=Obsidian
        StartupWMClass=md.obsidian.Obsidian
        Type=Application
        Version=1.5
      '';
    })

    # Private files (conditional)
    (lib.mkIf private {
      # sooper serious secrets zomg
      ".pypirc".source    = link "${secret.dst}/etc/pypirc";
      ".netrc".source     = link "${secret.dst}/etc/netrc";
      ".ssh".source       = link "${secret.dst}/etc/ssh";

      # gitlab
      ".config/glab-cli/config.yml".source = link "${secret.dst}/etc/glab-cli-config.yml";
    })
  ];

  # PATH for login shells (consolidated with conditional private paths)
  home.sessionPath = [
    "${lord.dst}/bin"
    "${exec.dst}/bin"
    "${personal.dst}/bin"
  ] ++ lib.optionals private [
    "${secret.dst}/bin"
    "${secret.dst}/bin/o"
  ];
  home.sessionVariables = lib.mkIf desktop desktopDefaults.sessionVariables;

  # Bash configuration (consolidated with conditional private sources)
  programs.bash = {
    enable = true;
    bashrcExtra = ''
      if [ -f "${lord.dst}/etc/bashrc" ]; then
        source "${lord.dst}/etc/bashrc"
      fi
      if [ -f "${exec.dst}/etc/bashrc" ]; then
        source "${exec.dst}/etc/bashrc"
      fi
      if [ -f "${personal.dst}/etc/bashrc" ]; then
        source "${personal.dst}/etc/bashrc"
      fi
    '' + lib.optionalString private ''
      if [ -f "${secret.dst}/etc/bashrc" ]; then
        source "${secret.dst}/etc/bashrc"
      fi
    '' + ''
      if [ -f "${root.dst}/etc/bashrc" ]; then
        source "${root.dst}/etc/bashrc"
      fi
    '' + lib.optionalString desktop ''
      # Keep the shell and desktop launchers on the same app preferences.
      ${lib.toShellVars desktopDefaults.sessionVariables}
      if ! command -v "$TERMINAL" >/dev/null 2>&1; then
        TERMINAL=${lib.escapeShellArg desktopDefaults.apps.terminal-fallback.command}
      fi
      export BROWSER TERMINAL EDITOR VISUAL GEDITOR
    '';
  };

  xdg.configFile = {
    # Leave Ranger's config directories writable for its Python packages.
    ranger = {
      source = ./ranger;
      recursive = true;
    };
  } // lib.optionalAttrs desktop {
    "mpv/input.conf".text = ''
      WHEEL_UP add volume 5
      WHEEL_DOWN add volume -5
    '';

    "x-cinnamon-mimeapps.list".text = cinnamon.mimeApps;
    "xdg-terminals.list".text = lib.concatStringsSep "\n" (lib.unique [
      desktopDefaults.apps.terminal.desktopId
      desktopDefaults.apps.terminal-fallback.desktopId
    ]) + "\n";

  } // lib.optionalAttrs (desktop && conky.enable) {
    "autostart/conky.desktop".text = conky.desktopEntry;
  };
  # Let Home Manager install and manage itself.
  # programs.home-manager.enable = true;

  # Don't delete this
  home.stateVersion = "25.05";
}
