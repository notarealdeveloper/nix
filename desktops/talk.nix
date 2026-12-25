{ config, lib, pkgs, ... }:

let
  source = ./talk;
  settings = builtins.fromTOML (builtins.readFile (source + "/voxtype.toml"));
  pin = lib.splitString "  " (lib.trim (builtins.readFile (source + "/whisper-model")));
  model = pkgs.fetchurl { url = builtins.elemAt pin 1; sha256 = builtins.head pin; };
  session = {
    ConditionEnvironment = "XDG_SESSION_TYPE=x11";
    PartOf = lib.mkForce [ "graphical-session.target" ];
  };
  talk = pkgs.runCommandCC "wnix-talk" { buildInputs = [ pkgs.libx11 pkgs.libxi pkgs.libxtst ]; } ''
    mkdir -p "$out/bin"
    $CC -O2 -Wall -Wextra ${source}/wnix-talk.c -lX11 -lXtst -o "$out/bin/wnix-talk"
  '';
in
{
  services.voxtype = {
    enable = true;
    inherit settings;
    environment.PATH = lib.makeBinPath [ pkgs.bash pkgs.coreutils pkgs.which pkgs.xdotool ];
  };
  xdg.dataFile."voxtype/models/${baseNameOf model.url}".source = model;

  # The desktop session supplies DISPLAY, XAUTHORITY and the user's audio bus.
  systemd.user.services.voxtype = {
    Unit = session // { Wants = [ "wnix-talk.service" ]; };
    Service.ExecStart = lib.mkForce "${lib.getExe config.services.voxtype.package} -q daemon";
    Install.WantedBy = lib.mkForce [ "graphical-session.target" ];
  };
  systemd.user.services.wnix-talk = {
    Unit = {
      Description = "Hold Right Alt to dictate in X11";
      inherit (session) ConditionEnvironment;
      After = [ "voxtype.service" ];
      PartOf = [ "voxtype.service" ];
    };
    Service = {
      ExecStart = "${talk}/bin/wnix-talk";
      Environment = "PATH=${lib.makeBinPath [ config.services.voxtype.package ]}";
      Restart = "on-failure";
      RestartSec = 3;
    };
  };
}
