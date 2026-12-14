let
  settings = {
    desktopId = "hyprland-settings.desktop";
    command = "hyprland-settings";
    name = "Hyprland Settings";
    icon = "preferences-system";
  };
  appsFor = defaults: defaults.appsFor { fileManager = "thunar"; inherit settings; };

  home = { config, lib, options, pkgs, ... }:
    let
      defaults = import ./defaults.nix { inherit lib; };
      theme = import ./appearance.nix { inherit pkgs; };
      apps = appsFor defaults;
      files = defaults.fileManager;
      panel = defaults.panelSettings;
      input = defaults.input;
      conky = import ./conky.nix { inherit lib pkgs; };
      conkyEnabled = conky.enable && builtins.elem "hyprland" defaults.systemMonitor.sessions;
      thunarSelected = apps."file-manager".desktopId == "thunar.desktop";
      launch = app: "${pkgs.gtk3}/bin/gtk-launch ${lib.escapeShellArg app.desktopId}";
      hyprctl = "${pkgs.hyprland}/bin/hyprctl";
      shortcutRunner = pkgs.writeScript "hyprland-shortcut" ''
        #!${lib.getExe pkgs.bashInteractive}
        shortcut_command=$1
        source ${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh
        # Keep the compositor's XWayland connection when the Bash rc sets X11 defaults.
        session_display=''${DISPLAY-}
        session_xauthority=''${XAUTHORITY-}
        if [[ -r "$HOME/.bashrc" ]]; then
          source "$HOME/.bashrc"
        fi
        if [[ -n "$session_display" ]]; then
          export DISPLAY="$session_display"
        else
          unset DISPLAY
        fi
        if [[ -n "$session_xauthority" ]]; then
          export XAUTHORITY="$session_xauthority"
        else
          unset XAUTHORITY
        fi
        shopt -s expand_aliases
        eval -- "$shortcut_command"
      '';
      terminalHere = pkgs.writeShellScript "hyprland-terminal-here" ''
        title=$(${hyprctl} -j activewindow | ${lib.getExe pkgs.jq} -r '.title // ""')
        directory=''${title% - Thunar}
        directory=''${directory% - thunar}
        if [[ $directory == '~/'* ]]; then directory=$HOME/''${directory:2}; fi
        if [[ $directory != /* || ! -d $directory ]]; then
          directory=$(${pkgs.xdg-user-dirs}/bin/xdg-user-dir DESKTOP)
        fi
        exec ${lib.getExe pkgs.xdg-terminal-exec} --dir="$directory"
      '';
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
      runDialog = pkgs.writeShellScript "hyprland-run-dialog" ''
        command=$(${menu} --dmenu --prompt-only 'Run: ' </dev/null) || exit 0
        [[ -n "$command" ]] || exit 0
        exec ${shortcutRunner} "$command"
      '';
      settingsMenu = pkgs.writeShellScriptBin settings.command ''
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
        exec = lib.getExe' settingsMenu settings.command;
        categories = [ "Settings" ];
        noDisplay = true;
      };

      appletModules = {
        menu = [ "custom/menu" ];
        separator = [ "custom/separator" ];
        launchers = map (name: "custom/${name}") defaults.panel;
        task-list = [ "wlr/taskbar" ];
        workspaces = [ "hyprland/workspaces" ];
        tray = [ "tray" ];
        app-status = lib.optional (!(lib.any (applet: applet.name == "tray") defaults.applets)) "tray";
        notifications = [ "custom/notifications" ];
        keyboard = [ "hyprland/language" ];
        backlight = [ "backlight" ];
        network = [ "network" ];
        sound = [ "pulseaudio" ];
        battery = [ "battery" ];
        clock = [ "clock" ];
        show-desktop = [ "custom/show-desktop" ];
      };
      modulesAt = position: lib.unique (lib.concatMap
        (applet: appletModules.${applet.name} or [ ])
        (lib.filter (applet: applet.position == position) defaults.applets));
      panelPositions = lib.genAttrs' [ "left" "center" "right" ]
        (position: lib.nameValuePair "modules-${position}" (modulesAt position));
      panelConfig = (pkgs.formats.json { }).generate "hyprland-waybar.json" ({
        inherit (panel) position;
        ${if builtins.elem panel.position [ "top" "bottom" ] then "height" else "width"} = panel.height;
        layer = "top";
        "custom/menu" = {
          format = "";
          image-name = panel."menu-icon";
          icon-size = 22;
          tooltip-format = "Applications";
          on-click-release = menu;
        };
        "custom/separator" = {
          format = "│";
          tooltip = false;
        };
        "custom/notifications" = {
          format = "";
          image-name = "preferences-system-notifications-symbolic";
          icon-size = 18;
          tooltip-format = "Restore dismissed notification";
          on-click-release = "${pkgs.mako}/bin/makoctl restore";
        };
        "custom/show-desktop" = {
          format = "";
          image-name = "user-desktop-symbolic";
          icon-size = 18;
          tooltip-format = "Show desktop";
          on-click-release = "${hyprctl} eval 'wnix_show_desktop()'";
        };
        "wlr/taskbar" = {
          format = "{icon}";
          icon-size = 18;
          tooltip-format = "{title}";
          on-click = "activate";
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
        battery = {
          format = if panel."battery-display" == "percentage" then "{capacity}%" else "{icon}";
          format-icons = [ "󰂎" "󰁺" "󰁻" "󰁽" "󰁿" "󰂁" "󰁹" ];
        };
        clock = {
          # Waybar's chrono formatter does not support strftime flags.
          format = "{:${lib.replaceStrings [ "%-" ] [ "%" ] defaults.clock.format}}";
          interval = if defaults.clock."show-seconds" then 1 else 60;
        };
      } // panelPositions // lib.genAttrs' defaults.panel (name:
        lib.nameValuePair "custom/${name}" {
          format = "";
          image-name = apps.${name}.icon;
          icon-size = 22;
          tooltip-format = apps.${name}.name;
          on-click-release = launch apps.${name};
        }));
      panelColors = if theme.pillarInterface then {
        background = theme.palette.window;
        foreground = theme.palette.parchment;
        border = theme.palette.copper;
        hover = theme.palette.copper;
        accent = theme.palette.gold;
      } else {
        background = "rgba(33, 27, 32, 0.96)";
        foreground = "#eee3d8";
        border = "#8d5c4a";
        hover = "#4a3335";
        accent = "#ffcc96";
      };
      panelStyle = pkgs.writeText "hyprland-waybar.css" ''
        window#waybar {
          background: ${panelColors.background};
          color: ${panelColors.foreground};
          border-top: 1px solid ${panelColors.border};
          font-family: Sans;
          font-size: 12px;
        }
        .modules-left .module, .modules-center .module, .modules-right .module {
          margin: 3px 1px;
          padding: 0 7px;
          border-radius: 6px;
        }
        .modules-left .module:hover, #workspaces button.active {
          background: ${panelColors.hover};
          color: ${panelColors.accent};
        }
        #custom-menu { margin-left: 4px; }
        #workspaces button {
          color: ${panelColors.foreground};
          padding: 0 5px;
        }
        #clock { margin-right: 4px; }
      '';

      shellDispatcher = command: "hl.dsp.exec_cmd(${builtins.toJSON command})";
      screenshot = mode: copy: shellDispatcher
        ("${lib.getExe pkgs.hyprshot} ${mode}" + lib.optionalString copy " --clipboard-only");
      cycleWindow = next: ''
        function()
          hl.dispatch(hl.dsp.window.cycle_next({ next = ${builtins.toJSON next} }))
          hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
        end
      '';
      nativeActions = {
        decrease-opacity = "function() adjust_opacity(-0.1) end";
        increase-opacity = "function() adjust_opacity(0.1) end";
        minimize-window = "toggle_minimized";
        show-desktop = "wnix_show_desktop";
        maximize-window = ''hl.dsp.window.fullscreen({ mode = "maximized" })'';
        screenshot-screen = shellDispatcher ''
          directory=$(${pkgs.xdg-user-dirs}/bin/xdg-user-dir PICTURES)
          [ -d "$directory" ] || directory=$HOME
          GRIM_DEFAULT_DIR="$directory" ${lib.getExe pkgs.grim}
        '';
        screenshot-screen-copy = shellDispatcher
          "${lib.getExe pkgs.grim} - | ${pkgs.wl-clipboard}/bin/wl-copy --type image/png";
        screenshot-area = screenshot "-m region" false;
        screenshot-area-copy = screenshot "-m region" true;
        screenshot-window = screenshot "-m window -m active" false;
        screenshot-window-copy = screenshot "-m window -m active" true;
        open-home = shellDispatcher ''${launch apps."file-manager"} "$HOME"'';
        open-terminal-here = shellDispatcher (toString terminalHere);
        application-menu = shellDispatcher menu;
        run-dialog = shellDispatcher (toString runDialog);
        builtin-terminal = shellDispatcher (launch apps.terminal);
        close-window = "hl.dsp.window.close()";
        cycle-window = cycleWindow true;
        cycle-window-backward = cycleWindow false;
        previous-workspace = ''hl.dsp.focus({ workspace = "e-1" })'';
        next-workspace = ''hl.dsp.focus({ workspace = "e+1" })'';
        fullscreen-window = "hl.dsp.window.fullscreen()";
        float-window = ''hl.dsp.window.float({ action = "toggle" })'';
        exit-session = "hl.dsp.exit()";
        restart-desktop = shellDispatcher "${hyprctl} reload";
      } // lib.optionalAttrs thunarSelected {
        restart-file-manager = shellDispatcher "thunar --quit && thunar";
      } // lib.optionalAttrs conkyEnabled {
        restart-system-monitor = shellDispatcher "${pkgs.systemd}/bin/systemctl --user restart hyprland-conky.service";
      } // lib.genAttrs' [ "left" "right" "up" "down" ] (direction:
        lib.nameValuePair "focus-${direction}" ''hl.dsp.focus({ direction = "${direction}" })'');
      sharedKeys = map defaults.bindingKey defaults.bindings;
      desktopBindings = lib.filter (binding:
        !builtins.elem binding.action defaults.disabledBindings
        && !builtins.elem (defaults.bindingKey binding) sharedKeys
      ) (map defaults.parseBinding (lib.attrsToList ({
        "Alt+F2" = "run-dialog";
        "Alt+Tab" = "cycle-window";
        "Alt+Shift+Tab" = "cycle-window-backward";
        "Ctrl+Alt+Left" = "previous-workspace";
        "Ctrl+Alt+Right" = "next-workspace";
        Super_L = "application-menu";
        Super_R = "application-menu";
      } // lib.optionalAttrs (!lib.any (binding: binding.action == "close-window") defaults.bindings) {
        "Alt+F4" = "close-window";
        "Super+Q" = "close-window";
      })));
      renderBinding = binding:
        let
          inherit (binding) action;
          switch = builtins.match "switch-workspace-([1-9][0-9]*)" action;
          move = builtins.match "move-to-workspace-([1-9][0-9]*)" action;
          command = defaults.commandFor apps action;
          dispatcher = nativeActions.${action} or (
            if switch != null then "hl.dsp.focus({ workspace = ${builtins.head switch} })"
            else if move != null then "hl.dsp.window.move({ workspace = ${builtins.head move} })"
            else if command != null && action != "restart-system-monitor" then
              shellDispatcher "${shortcutRunner} ${lib.escapeShellArg command}"
            else null
          );
          chord = lib.concatStringsSep " + " (map lib.toUpper binding.modifiers ++ [ binding.key ]);
          release = lib.optionalString (builtins.match "(Alt|Control|Shift|Super)_[LR]" binding.key != null)
            ", release = true";
        in lib.optionalString (dispatcher != null)
          "hl.bind(${builtins.toJSON chord}, ${dispatcher}, { description = ${builtins.toJSON action}${release} })\n";

      thunarView = {
        list = "ThunarDetailsView";
        icons = "ThunarIconView";
        compact = "ThunarCompactView";
      }.${files.view};
      thunarZoom = {
        smallest = "25";
        smaller = "25";
        small = "38";
        standard = "50";
        large = "75";
        larger = "100";
        largest = "150";
      }.${files."list-zoom"};
      thunarMode = value: if value == "local" || value == "local-only" then "ONLY_LOCAL" else lib.toUpper value;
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
      home.packages = [ settingsMenu settingsEntry ];
      xdg.configFile."hyprland-mimeapps.list".text = defaults.mimeApps apps;

      xfconf = lib.mkIf thunarSelected {
        enable = true;
        settings.thunar = {
          default-view = thunarView;
          last-view = thunarView;
          last-details-view-zoom-level = "THUNAR_ZOOM_LEVEL_${thunarZoom}_PERCENT";
          last-location-bar = if files."location-entry" then "ThunarLocationEntry" else "ThunarLocationButtons";
          last-side-pane = "THUNAR_SIDEPANE_TYPE_${if files.sidebar then "SHORTCUTS" else "HIDDEN_SHORTCUTS"}";
          last-show-hidden = files."show-hidden";
          last-window-maximized = files.maximized;
          misc-expandable-folders = files."expand-folders";
          misc-exec-shell-scripts-by-default = "THUNAR_EXECUTE_SHELL_SCRIPT_${{
            display = "NEVER";
            execute = "ALWAYS";
            ask = "ASK";
          }.${files."open-executable-text"}}";
          misc-folder-item-count = "THUNAR_FOLDER_ITEM_COUNT_${thunarMode files."folder-item-counts"}";
          misc-thumbnail-mode = "THUNAR_THUMBNAIL_MODE_${thunarMode files.thumbnails}";
          misc-window-title-style = "THUNAR_WINDOW_TITLE_STYLE_${if files."full-path-titles" then "FULL_PATH" else "FOLDER_NAME"}_WITH_THUNAR_SUFFIX";
        };
      };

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
              kb_options = ${builtins.toJSON (lib.concatStringsSep "," defaults.xkbOptions)},
              repeat_delay = ${toString input."repeat-delay"},
              repeat_rate = ${toString (if input."repeat-interval" > 0 then builtins.div 1000 input."repeat-interval" else 0)},
              touchpad = {
                natural_scroll = ${builtins.toJSON input."natural-scroll"},
                tap_to_click = ${builtins.toJSON input."tap-to-click"},
              },
            },
            general = { gaps_in = 4, gaps_out = 8, border_size = 2 },
            decoration = { rounding = 6 },
            misc = { force_default_wallpaper = 0, disable_hyprland_logo = true },
          })

          local opacity = {}
          local function adjust_opacity(step)
            local window = hl.get_active_window()
            if not window then return end
            local value = math.max(0.2, math.min(1, (opacity[window.address] or 1) + step))
            opacity[window.address] = value
            hl.dispatch(hl.dsp.window.set_prop({ window = window, prop = "opacity", value = tostring(value) }))
          end
          hl.on("window.close", function(window)
            opacity[window.address] = nil
          end)

          -- The same key restores the window from the scratchpad on its next press.
          local function toggle_minimized()
            local minimized = hl.get_workspace("special:wnix-minimized")
            local window = minimized and minimized:get_windows()[1]
            local workspace = hl.get_active_workspace()
            if window and workspace then
              hl.dispatch(hl.dsp.window.move({ window = window, workspace = workspace }))
              hl.dispatch(hl.dsp.focus({ window = window }))
            elseif hl.get_active_window() then
              hl.dispatch(hl.dsp.window.move({ workspace = "special:wnix-minimized", follow = false }))
            end
          end

          local previous_workspace = {}
          function wnix_show_desktop()
            local workspace = hl.get_active_workspace()
            if not workspace then return end
            local monitor = workspace.monitor
            if not monitor then return end
            local desktop = "name:wnix-desktop-" .. monitor.id
            if workspace == hl.get_workspace(desktop) then
              hl.dispatch(hl.dsp.focus({ workspace = previous_workspace[monitor.id] or "previous" }))
            else
              previous_workspace[monitor.id] = workspace.addressable_name
              hl.dispatch(hl.dsp.focus({ workspace = desktop }))
            end
          end

          ${lib.concatMapStrings renderBinding (defaults.bindings ++ desktopBindings)}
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
      } // lib.optionalAttrs conkyEnabled {
        hyprland-conky = lib.recursiveUpdate
          (sessionService "Hyprland system monitor" (lib.getExe conky.package))
          { Service.Environment = [ "XDG_SESSION_DESKTOP=hyprland" ]; };
      };
    };
in
{
  inherit home;

  system = { config, lib, pkgs, ... }: {
    programs.hyprland.enable = true;
    programs.thunar.enable = true;
    services.gvfs.enable = true;
    environment.etc."xdg/hyprland-mimeapps.list".text =
      let defaults = import ./defaults.nix { inherit lib; };
      in defaults.mimeApps (appsFor defaults);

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
