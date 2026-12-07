{ config, lib, desktop, ... }:

let
  inherit (config.home) homeDirectory;
  defaults = import ./defaults.nix { inherit lib; };
  directories = defaults.homeDirectories homeDirectory;
in
lib.mkIf desktop {
  xdg.userDirs = {
    enable = true;
    createDirectories = true;
    setSessionVariables = false;
    inherit (directories) desktop videos;
    download = directories.downloads;
    # XDG uses the home directory for disabled user dirs.
    documents = homeDirectory;
    music = homeDirectory;
    pictures = directories.screenshots;
    projects = homeDirectory;
    publicShare = homeDirectory;
    templates = homeDirectory;
  };

  # KDE and QDE start with their own XDG_CONFIG_HOME.
  xdg.configFile = lib.listToAttrs (lib.concatMap (profile:
    map (file: lib.nameValuePair "${profile}/${file}" {
      inherit (config.xdg.configFile.${file}) source;
    }) [ "user-dirs.dirs" "user-dirs.conf" ]
  ) [ "kde-x11" "qde-x11" ]);

  dconf.settings."org/gnome/gnome-screenshot" = {
    auto-save-directory = "file://${directories.screenshots}";
    last-save-directory = "file://${directories.screenshots}";
  };

  home.sessionVariables.yhwh_recordings_directory = directories.videos;
  # The personal Bash profile sources .bashrc directly.
  programs.bash.sessionVariables.yhwh_recordings_directory = directories.videos;
}
