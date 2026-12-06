{
  wallpaper = ../os/binnamon-wallpaper.png;

  apps = {
    browser = {
      name = "Google Chrome";
      command = "google-chrome-stable";
      desktopId = "google-chrome.desktop";
      icon = "google-chrome";
    };
    terminal = {
      name = "Ghostty";
      command = "ghostty";
      desktopId = "com.mitchellh.ghostty.desktop";
      icon = "com.mitchellh.ghostty";
    };
    obsidian = {
      name = "Obsidian";
      command = "obsidian";
      desktopId = "md.obsidian.Obsidian.desktop";
      icon = "obsidian";
    };
    yhwh = {
      name = "YHWH";
      command = "yhwh-desktop";
      desktopId = "yhwh.desktop";
      icon = "yhwh";
    };
  };

  # Each desktop supplies its own file manager and settings application.
  panel = [ "obsidian" "yhwh" "browser" "fileManager" "terminal" "settings" ];

  browserMimeTypes = [
    "text/html"
    "application/xhtml+xml"
    "x-scheme-handler/http"
    "x-scheme-handler/https"
  ];
}
