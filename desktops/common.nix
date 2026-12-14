{ lib, pkgs, ... }:

let
  defaults = import ./defaults.nix { inherit lib; };
  inherit (defaults) apps appSettings;
  appearance = import ./appearance.nix { inherit pkgs; };
  conky = import ./conky.nix { inherit lib pkgs; };
  relativeDirectories = lib.mapAttrs (_: path:
    if path == "." then "" else lib.removePrefix "./" path
  ) (defaults.homeDirectories ".");
  chromeDirectories = defaults.homeDirectories "/home/\${user_name}";
  firefoxDirectories = defaults.homeDirectories "\${home}";
  kdeDirectories = defaults.homeDirectories "$HOME";
  appPackages = {
    chrome = pkgs.google-chrome;
    firefox = pkgs.firefox;
    ghostty = pkgs.ghostty;
    gnome-terminal = pkgs.gnome-terminal;
    konsole = pkgs.kdePackages.konsole;
    nemo = pkgs.nemo;
    dolphin = pkgs.kdePackages.dolphin;
    thunar = pkgs.thunar;
    vim = pkgs.vim-full;
    gedit = pkgs.gedit;
    obsidian = pkgs.obsidian;
  };
  selectedPackages = lib.filter (package: package != null) (map (id:
    appPackages.${appSettings.${id} or id} or null
  ) (lib.unique (defaults.panel ++ [
    "browser" "terminal" "terminal-fallback" "file-manager" "editor" "graphical-editor"
  ])));
in
{
  environment.systemPackages = selectedPackages ++ [
    pkgs.gnome-screenshot
    pkgs.wnix
    pkgs.kdePackages.kpmcore
    (pkgs.callPackage ./yhwh.nix { })
  ]
    ++ appearance.packages
    ++ lib.optional conky.enable conky.package;

  # Ark's Calamares partition page uses the KPMCore system service.
  services.dbus.packages = [ pkgs.kdePackages.kpmcore ];
  security.polkit.enablePkexecWrapper = true;

  environment.sessionVariables = defaults.sessionVariables;
  environment.etc."xdg/autostart/conky.desktop" = lib.mkIf conky.enable {
    text = conky.desktopEntry;
  };

  # Use the same paths on a first login before Home Manager has run.
  environment.etc."xdg/user-dirs.defaults".text = lib.generators.toKeyValue { } {
    DESKTOP = relativeDirectories.desktop;
    DOWNLOAD = relativeDirectories.downloads;
    DOCUMENTS = "";
    MUSIC = "";
    PICTURES = relativeDirectories.screenshots;
    PROJECTS = "";
    PUBLICSHARE = "";
    TEMPLATES = "";
    VIDEOS = relativeDirectories.videos;
  };

  # Chrome excludes Desktop when choosing its own default on Linux.
  environment.etc."opt/chrome/policies/managed/desktop-downloads.json".text = builtins.toJSON {
    DownloadDirectory = chromeDirectories.downloads;
  };
  environment.etc."firefox/policies/policies.json".text = builtins.toJSON {
    policies = {
      DownloadDirectory = firefoxDirectories.downloads;
      PromptForDownloadLocation = false;
    };
  };

  # Spectacle otherwise adds Screenshots and Screencasts to its XDG paths.
  environment.etc."xdg/spectaclerc".text = ''
    [ImageSave]
    imageSaveLocation[$e]=file://${kdeDirectories.screenshots}
    [VideoSave]
    videoSaveLocation[$e]=file://${kdeDirectories.videos}
  '';

  xdg.mime.defaultApplications = defaults.mimeApplications apps;

  xdg.terminal-exec = {
    enable = true;
    settings.default = lib.unique [ apps.terminal.desktopId apps.terminal-fallback.desktopId ];
  };
}
