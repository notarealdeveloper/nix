# native nixos

{ config, lib, pkgs, ... }:

let
  consoleFont = pkgs.runCommand "LatGrkCyr-16x32.psfu" {
    nativeBuildInputs = [ pkgs.psftools ];
  } ''
    gzip -dc ${pkgs.kbd}/share/consolefonts/LatGrkCyr-8x16.psfu.gz \
      | psfxform --scale --width=16 --height=32 --psf2 > "$out"
  '';
in

{

  console.font = "${consoleFont}";

  services.gpm = {
    enable = true;
    protocol = "imps2";
  };

  # bootloader
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 5;
  boot.loader.efi.canTouchEfiVariables = true;

  # kernel
  boot.kernelPackages = pkgs.linuxPackages_latest;

  services.xserver.displayManager.lightdm = {
    enable = true;
    greeters.gtk.enable = true;
    greeters.slick.enable = false; # is it a bug that this is required? find out :)
  };

  systemd.services.display-manager.aliases = lib.mkIf
    config.services.xserver.displayManager.lightdm.enable
    [ "lightdm.service" ];

  systemd.services.lightdm-jason-avatar = {
    description = "Set Jason's LightDM profile picture";
    wantedBy = [ "graphical.target" ];
    before = [ "display-manager.service" ];
    requires = [ "accounts-daemon.service" ];
    after = [ "accounts-daemon.service" ];
    path = [ pkgs.jq pkgs.systemd ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    # AccountsService makes the picture readable by the greeter outside Jason's home.
    script = ''
      user_path=$(busctl --system --json=short call org.freedesktop.Accounts \
        /org/freedesktop/Accounts org.freedesktop.Accounts FindUserByName s jason \
        | jq -er '.data[0]')
      busctl --system call org.freedesktop.Accounts "$user_path" \
        org.freedesktop.Accounts.User SetIconFile s ${./lightdm-jason.jpg}
    '';
  };

  system.stateVersion = "25.05";
}
