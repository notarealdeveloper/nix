# Desktop preferences

These files are the OS- and desktop-independent source for intentional
preferences. Nix compiles them into native settings for Cinnamon, KDE Plasma,
and Hyprland. The adapters live under [desktops](../desktops). YHWH Cinnamon
ships its desktop defaults with the fork and uses the shared full-screen
screenshot keys and XDG user folders.
Each desktop keeps its existing settings and shortcuts where these files leave
them unspecified.
Keep native schema and widget IDs in those adapters. The original setup scripts
are preserved under [reference/setup](../reference/setup).

| File | What to edit |
| --- | --- |
| `keybindings` | One `Ctrl+Alt+B = open-terminal` per line. Use `run command args` for a program on your PATH, or `none = action` to clear a native binding. Multiple keys can call the same action. |
| `default-apps` | Choose a program for each role. `file-manager = native` selects Nemo, Dolphin, or Thunar. `terminal-fallback` is used when the preferred terminal is unavailable. |
| `user-dirs` | Set paths for the desktop, downloads, screenshots, and videos. Use `~` for your home directory. Other XDG user directories default to home. |
| `file-manager` | Default view, zoom, sidebar, thumbnails, and toolbar buttons, where the file manager supports them. |
| `panel/launchers` | One app or role per line, in display order. |
| `panel/applets`, `panel/layout`, `panel/clock` | Order applets within each slot, set the panel edge and height, and choose a strftime clock format. |
| `system-monitor` | Set `enabled`, the sessions to start Conky in, its corner, size, update interval, and host-specific margins. |
| `input`, `appearance` | Keyboard and touchpad behavior, fonts, theme names, and the wallpaper path relative to this repository. |
| `lock-screen`, `sound`, `privacy` | Lock screen text and clock, event sounds, volume amplification, and recent-file history. |
| `editor`, `terminal` | Editor font, indentation and wrapping, and the GNOME Terminal profile used by the fallback terminal. |

Blank lines and lines starting with `#` are ignored. Built-in app IDs include
`chrome`, `firefox`, `ghostty`, `gnome-terminal`, `konsole`, `nemo`, `dolphin`,
`thunar`, `vim`, `gedit`, `obsidian`, and `yhwh`. To register another installed
app, add a line such as `app.vivaldi = vivaldi-stable vivaldi-stable.desktop`,
then use `vivaldi` as the role value or a launcher. `run` shortcuts that call
personal helpers use the login PATH. In Hyprland they run in noninteractive
Bash with the Home Manager session environment and `~/.bashrc`.

Use `make check` to evaluate both laptops and their stage-one configurations.
Apply the normal NixOS or Home Manager configuration to pick up edits. Sign
out and back in for settings applied at desktop startup, including Plasma
shortcuts and Conky.

Pillar of Fire is the default interface theme. Its palette and styles
supply GTK 2–4 and the Cinnamon shell. KDE uses the
palette with Breeze on Qt 6.
Hyprland uses the GTK theme for applications and the palette for Waybar.
Cinnamon lists Pillar of Fire as Mixed, and gedit's Classic scheme uses a light
editing area. [Theme sources](<themes/Pillar of Fire>)

Numix Circle is the current default icon theme. The Pillar of Fire icon theme
uses copper-rimmed circles for applications and sandstone folders, with Numix
Circle supplying additional icons. The icon theme is named
Pillar of Fire in its metadata. Cinnamon's advanced icon chooser shows the
directory name `PillarOfFire`. [Icon sources](icons/PillarOfFire)

- `F9` and `Print` take a full-screen screenshot. Both Cinnamon sessions and
  KDE use `gnome-screenshot`. Hyprland uses `grim` for native Wayland capture.
- `Alt+Shift+F9` copies the focused window. Use `Ctrl+Alt` with a function
  key to switch to the corresponding Linux virtual console.
- The `Super+E` and `Super+I` bindings switch input methods across desktops.
  Use `Alt+Shift+E` for the file manager and `Ctrl+Alt+B` for the terminal.
- Hyprland's `Alt+Tab` and `Alt+Shift+Tab` cycle windows on the current
  workspace. `Alt+F2` runs a command and `Alt+F4` closes the focused window.
  Tapping either Super key opens the application menu.
- The panel uses each desktop's available applets. Waybar folds app status into
  its tray and omits applets without equivalents. Plasma displays the date and
  time in separate fields. Nemo supports the full toolbar selection. Dolphin
  and Thunar apply supported file-manager preferences and use their own toolbars.
- Hyprland's minimize action sends a window to a scratchpad. Show desktop switches
  to an empty workspace on the active monitor.
- Conky starts in Cinnamon by default. Set `sessions` to any combination of
  `cinnamon yhwh-cinnamon kde hyprland` to change where it starts.

## Dictation

In Jason’s X11 sessions, focus a text field, hold **Right Alt** for about
a third of a second, wait for the recording notification and speak. Release
to type. A tap keeps Compose. Select the microphone in Sound Settings.
Voxtype transcribes English locally with Whisper `base.en` and limits each
recording to a minute. Check the recorder with `voxtype status`. For a
manual start and stop, use `voxtype record toggle` twice.

[Home Manager](../desktops/talk.nix) installs the
[settings](../desktops/talk/voxtype.toml), [model](../desktops/talk/talk.env)
and [Right Alt handler](../desktops/talk/wnix-talk.c). Edit those sources
and run `make system` followed by `systemctl --user restart voxtype`.
Run `make update-talk` to replace all three with the versions in Wnix
Cinnamon. The X11 handler does not run in Hyprland.
