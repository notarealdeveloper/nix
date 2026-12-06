let
  defaults = import ./defaults.nix;
  fileManager = {
    desktopId = "thunar.desktop";
    name = "Thunar";
    icon = "org.xfce.thunar";
  };
  settings = {
    desktopId = "hyprland-settings.desktop";
    name = "Hyprland Settings";
    icon = "preferences-system";
  };
  apps = defaults.apps // { inherit fileManager settings; };

  home = { config, lib, options, pkgs, ... }:
    let
      launch = app: "${pkgs.gtk3}/bin/gtk-launch ${lib.escapeShellArg app.desktopId}";
      menuConfig = pkgs.writeText "hyprland-fuzzel.ini" ''
        [main]
        anchor=bottom-left
        x-margin=8
        y-margin=8
        font=Sans:size=11

        [colors]
        background=211b20fa
        text=eee3d8ff
        match=f3ad67ff
        selection=4a3335ff
        selection-text=fff2e3ff
        selection-match=f3ad67ff
        border=ab7359ff
      '';
      menu = "${lib.getExe pkgs.fuzzel} --config ${menuConfig}";
      settingsMenu = pkgs.writeShellScript "hyprland-settings" ''
        choice=$(printf '%s\n' Display Sound Network | ${menu} --dmenu --prompt 'Settings: ') || exit 0
        case "$choice" in
          Display) exec ${lib.getExe pkgs.nwg-displays} ;;
          Sound) exec ${lib.getExe pkgs.hyprpwcenter} ;;
          Network) exec ${pkgs.networkmanagerapplet}/bin/nm-connection-editor ;;
        esac
      '';
      settingsEntry = pkgs.makeDesktopItem {
        name = lib.removeSuffix ".desktop" settings.desktopId;
        desktopName = settings.name;
        inherit (settings) icon;
        exec = toString settingsMenu;
        categories = [ "Settings" ];
        noDisplay = true;
      };

      panelConfig = (pkgs.formats.json { }).generate "hyprland-waybar.json" ({
        position = "bottom";
        layer = "top";
        height = 38;
        modules-left = [ "custom/menu" ] ++ map (name: "custom/${name}") defaults.panel
          ++ [ "hyprland/workspaces" ];
        modules-right = [ "tray" "backlight" "pulseaudio" "network" "battery" "clock" ];
        "custom/menu" = {
          format = "";
          image-name = "view-app-grid-symbolic";
          icon-size = 22;
          tooltip-format = "Applications";
          on-click-release = menu;
        };
        "hyprland/workspaces".format = "{id}";
        backlight.format = "☀ {percent}%";
        pulseaudio = {
          format = "♪ {volume}%";
          format-muted = "Muted";
          on-click = lib.getExe pkgs.hyprpwcenter;
        };
        network = {
          format-wifi = "{essid}";
          format-ethernet = "Wired";
          format-disconnected = "Offline";
          on-click = "${pkgs.networkmanagerapplet}/bin/nm-connection-editor";
        };
        battery.format = "{capacity}%";
        clock.format = "{:%a %b %d   %H:%M}";
      } // lib.genAttrs' defaults.panel (name:
        lib.nameValuePair "custom/${name}" {
          format = "";
          image-name = apps.${name}.icon;
          icon-size = 22;
          tooltip-format = apps.${name}.name;
          on-click-release = launch apps.${name};
        }));
      panelStyle = pkgs.writeText "hyprland-waybar.css" ''
        window#waybar {
          background: rgba(33, 27, 32, 0.96);
          color: #eee3d8;
          border-top: 1px solid #8d5c4a;
          font-family: Sans;
          font-size: 12px;
        }
        .modules-left .module, .modules-right .module {
          margin: 3px 1px;
          padding: 0 7px;
          border-radius: 6px;
        }
        .modules-left .module:hover, #workspaces button.active {
          background: #4a3335;
          color: #ffcc96;
        }
        #custom-menu { margin-left: 4px; }
        #workspaces button {
          color: #eee3d8;
          padding: 0 5px;
        }
        #clock { margin-right: 4px; }
      '';
      sessionService = description: command: {
        Unit = {
          Description = description;
          PartOf = [ "hyprland-session.target" ];
          After = [ "hyprland-session.target" ];
        };
        Service = {
          ExecStart = command;
          Restart = "on-failure";
        };
        Install.WantedBy = [ "hyprland-session.target" ];
      };
    in
    {
      home.packages = [ settingsEntry ];
      wayland.windowManager.hyprland = {
        enable = true;
        package = null;
        portalPackage = null;
        configType = "lua";
        systemd.variables = options.wayland.windowManager.hyprland.systemd.variables.default
          ++ [ "XDG_DATA_DIRS" "XDG_CONFIG_DIRS" ];
        extraConfig = ''
          hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

          hl.config({
            input = {
              kb_options = "caps:escape,compose:ralt",
              touchpad = { natural_scroll = true, tap_to_click = true },
            },
            general = { gaps_in = 4, gaps_out = 8, border_size = 2 },
            decoration = { rounding = 6 },
            misc = { force_default_wallpaper = 0, disable_hyprland_logo = true },
          })

          hl.bind("SUPER + Return", hl.dsp.exec_cmd(${builtins.toJSON (launch apps.terminal)}))
          hl.bind("CTRL + ALT + B", hl.dsp.exec_cmd(${builtins.toJSON (launch apps.terminal)}))
          hl.bind("SUPER + B", hl.dsp.exec_cmd(${builtins.toJSON (launch apps.browser)}))
          hl.bind("SUPER + E", hl.dsp.exec_cmd(${builtins.toJSON (launch apps.fileManager)}))
          hl.bind("SUPER + I", hl.dsp.exec_cmd(${builtins.toJSON (launch apps.settings)}))
          hl.bind("SUPER + Space", hl.dsp.exec_cmd(${builtins.toJSON menu}))
          hl.bind("SUPER + Q", hl.dsp.window.close())
          hl.bind("SUPER + F", hl.dsp.window.fullscreen())
          hl.bind("SUPER + V", hl.dsp.window.float({ action = "toggle" }))
          hl.bind("SUPER + SHIFT + Q", hl.dsp.exit())
          for _, direction in ipairs({ "left", "right", "up", "down" }) do
            hl.bind("SUPER + " .. direction, hl.dsp.focus({ direction = direction }))
          end
          for workspace = 1, 10 do
            local key = tostring(workspace % 10)
            hl.bind("SUPER + " .. key, hl.dsp.focus({ workspace = workspace }))
            hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
          end
          hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
          hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

          -- The display settings GUI writes these optional per-machine overrides.
          for _, name in ipairs({ "monitors", "workspaces" }) do
            local path = ${builtins.toJSON "${config.xdg.configHome}/hypr/"} .. name .. ".lua"
            local file = io.open(path, "r")
            if file then
              file:close()
              dofile(path)
            end
          end
        '';
      };

      systemd.user.services = {
        hyprland-panel = sessionService "Hyprland bottom panel"
          "${lib.getExe pkgs.waybar} --config ${panelConfig} --style ${panelStyle}";
        hyprland-wallpaper = sessionService "Hyprland wallpaper"
          "${lib.getExe pkgs.swaybg} --mode fill --image ${defaults.wallpaper}";
        hyprland-polkit = sessionService "Hyprland PolicyKit authentication agent"
          "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
        hyprland-notifications = sessionService "Hyprland notification daemon"
          (lib.getExe pkgs.mako);
      };
    };
in
{
  inherit home;

  system = { config, lib, pkgs, ... }: {
    programs.hyprland.enable = true;
    programs.thunar.enable = true;
    services.gvfs.enable = true;
    environment.etc."xdg/hyprland-mimeapps.list".text = ''
      [Default Applications]
      inode/directory=${fileManager.desktopId};
    '';

    # Thunar seeds its context menu from this file when first opened.
    environment.etc."xdg/Thunar/uca.xml".source = pkgs.runCommand "thunar-custom-actions.xml" { } ''
      substitute ${config.programs.thunar.finalPackage}/etc/xdg/Thunar/uca.xml "$out" \
        --replace-quiet 'exo-open --working-directory %f --launch TerminalEmulator' \
          '${lib.getExe config.xdg.terminal-exec.package} --dir=%f' \
        --replace-quiet 'xfce-open --working-directory %f --launch TerminalEmulator' \
          '${lib.getExe config.xdg.terminal-exec.package} --dir=%f'
    '';
    home-manager.users.jason.imports = [ home ];
  };
}
