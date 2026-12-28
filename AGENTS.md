# Repository instructions

Use master as the default branch for new repositories. Run `git init` without
`-b` so Git honors `init.defaultBranch`. Pass master when a tool requires an
explicit default branch name. Use master as the base branch for pull requests.

Treat `etc/*` as OS- and desktop-environment-independent user preferences.
Compile them into native Nix and Home Manager configuration for every relevant
OS and desktop session in this repo. Leave settings absent from `etc/*` to each
desktop and preserve its existing shortcuts and defaults. Keep a shortcut that
belongs to one desktop in that desktop's adapter unless the user asks to share
it. Keep desktop IDs, schema keys, widget IDs, and other implementation details
in the adapters. When a desktop lacks an equivalent, use its closest reasonable
behavior and record the difference in
[etc/README.md](etc/README.md).

Keep the full-screen screenshot keys in `etc/keybindings`. Both Cinnamon
sessions and Plasma must run `gnome-screenshot` for this action. Use its
recipe from the pinned X11 nixpkgs with the main system's libraries. Install
it in the desktop system profile so it is also available from the shell. Apply
the shared keys to YHWH Cinnamon through its `yhwh_cinnamon` dconf database.
Hyprland uses `grim` for Wayland capture.

Keep Ctrl+Alt free of modifier-only actions so Linux virtual console
switching can receive Ctrl+Alt with a function key.

Keep Right Alt tap for Compose and hold for offline dictation in Jason’s
X11 sessions. Use Voxtype with the model and keyboard handler in
`desktops/talk/`. Run `make update-talk` to refresh these three files from
Wnix Cinnamon, then `make check` and `make system ACTION=dry-activate`.
Check `voxtype status` after activation. Test key events on a private X
display and use synthetic speech for automated tests.

Keep Conky's palette in `desktops/conky.lua` and its screen margins in
`etc/system-monitor`. Keep the background at 50% opacity using the alpha
channel of `own_window_color` and the foreground fully opaque.
Run `wnix-conky restart` after changing padding so the window resizes
to fit the graphs and process list.
For a second photo beside the clock, link a landscape photo (3:2) to
`~/.local/share/conky/doge.jpg`. Keep the account picture in `~/.face`.

Run Hyprland's user-command shortcuts in noninteractive Bash with the Home
Manager session environment and `~/.bashrc`. Preserve the compositor's
display environment and keep its native actions independent of shell startup.

Add only intentional preferences, such as ones set in a setup script, Nix
module, or a relevant dconf setting. Keep the editable files short and
line-oriented. Use [reference/setup](reference/setup) for migration history.

Use the yhwh-cinnamon flake for the YHWH Cinnamon login. It pins the desktop
runtime and file manager and supplies its own Cinnamon settings defaults.
Keep the LightDM session menu under /etc/lightdm/desktops. Updating that menu
must preserve graphical logins. Standard Cinnamon stays the default seat
session. Use a dry activation to check service restarts before a live switch.

Use `yhwhs-sacred-landfill/yhwh-monolith` for the pinned YHWH Electron desktop
package in `desktops/yhwh.nix`. Its build uses the bundled `src/yhwh-default`.

Package external kernel modules with `config.boot.kernelPackages.callPackage`
and register them in `boot.extraModulePackages`. Pin their sources so each
machine can build them against its selected kernel. Keep the Rubberhose
kernel module and the `hose` command on the same source pin in
`os/rubberhose.nix`.

## Local Linux boot entry

On Turing, plain `make` switches to the regular NixOS system.
If `../../new-human-shell/linux/arch/x86/boot/bzImage` exists, it also
installs `NixOS (LD)` for that generation. Stock stays the default.
A missing image gives a stock-only generation even when an older
snapshot exists. Stage-one builds stay independent.

Finish `make -j$(nproc)` in the Linux checkout first. Use
`make LINUX=/path/to/linux` here for another in-tree build. Keep the
kernel package copy-only in `os/linux/default.nix`. Patch the copied
Kbuild host tools to use the current Nix interpreters and libraries so
external modules can build after a nixpkgs update. The LD specialisation
inherits the full configuration and changes only the kernel packages.
NixOS builds each initrd and Rubberhose module for its own kernel.

Run `make linux` followed by `make linux-check` to verify the staged
image, both initrds and both Rubberhose modules without installing.
`make system ACTION=boot` installs that snapshot without switching.
`make linux-boot` stages the current build and installs it for next boot.
The ignored `.linux-<host>` link keeps the snapshot in the Nix store.
Remove `.linux-<host>.inputs` to force repackaging on the next `make`.

## System tools

Expose `pkg-config` metadata through the standard profile directories in the
full system configuration. Add libraries needed by regular-shell C builds to
`cDevelopmentLibraries` in `configuration.nix`. The list installs their
development outputs and supplies `CPATH` and `LIBRARY_PATH` for direct
compiler invocations. Take the C library for the default Python from the
interpreter behind its `withPackages` environment so both use the same version.

Provide `musl-gcc` for ix ports through the full system configuration. Use
the nixpkgs musl-targeting GCC and clear the host C library search paths
in its launcher so ix can link static musl binaries from a regular shell.

Install shared command-line tools in the NixOS system package lists and
Jason's Home Manager packages through `/etc/profiles/per-user/jason`. On
Turing, use `make system` or `make home` to apply both together.
Keep the `nix profile` link under the XDG state directory. Set
`use-xdg-base-directories` in the shared NixOS `nix.settings` so Home
Manager inherits it and clients never send it as a restricted override.

Install Ark as the `wnix` package. Keep its source snapshot in the overlay
in sync with `new-human-shell/wnix` using `make update-wnix`. Pass
`WNIX_SOURCE=/path/to/wnix` when the checkouts are in separate workspaces.
Keep the Wnix panel entry in the Cinnamon adapter.
Use the XP installer artwork for the ix preview launcher. Match its
`StartupWMClass` to the xterm class used by ix's `make db-run`.
