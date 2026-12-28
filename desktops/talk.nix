{ lib, pkgs, ... }:

let
  read = path: builtins.fromTOML (builtins.readFile path);
  pin = read ./talk/talk.env;
  model = pkgs.fetchurl { url = pin.model_url; sha256 = pin.model_sha256; };

  # Use the same optimized CPU build as Wnix on Turing.
  voxtype = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "voxtype";
    inherit (pin) version;
    src = pkgs.fetchurl {
      url = "https://github.com/peteonrails/voxtype/releases/download/v${version}/voxtype-${version}-linux-x86_64-avx2";
      sha256 = pin.avx2;
    };
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.autoPatchelfHook ];
    buildInputs = [ pkgs.alsa-lib pkgs.stdenv.cc.cc.lib ];
    installPhase = ''install -Dm755 "$src" "$out/bin/voxtype"'';
    meta.mainProgram = "voxtype";
  };
  talk = pkgs.runCommandCC "wnix-talk" { buildInputs = [ pkgs.libx11 pkgs.libxi pkgs.libxtst ]; } ''
    mkdir -p "$out/bin"
    $CC -O2 -Wall -Wextra ${./talk/wnix-talk.c} -lX11 -lXtst -o "$out/bin/wnix-talk"
  '';
in
{
  services.voxtype = {
    enable = true;
    package = voxtype;
    settings = read ./talk/voxtype.toml;
    environment.PATH = lib.makeBinPath (with pkgs; [ bash coreutils which libnotify xclip xdotool ]);
  };
  xdg.dataFile."voxtype/models/${baseNameOf pin.model_url}".source = model;

  # The desktop session supplies DISPLAY, XAUTHORITY and the user's audio bus.
  systemd.user.services.voxtype = {
    Unit = {
      ConditionEnvironment = "XDG_SESSION_TYPE=x11";
      PartOf = lib.mkForce [ "graphical-session.target" ];
      Wants = [ "wnix-talk.service" ];
    };
    # Quiet mode keeps transcriptions out of the journal.
    Service.ExecStart = lib.mkForce "${lib.getExe voxtype} -q daemon";
    Install.WantedBy = lib.mkForce [ "graphical-session.target" ];
  };
  systemd.user.services.wnix-talk = {
    Unit = {
      Description = "Hold Right Alt to dictate in X11";
      ConditionEnvironment = "XDG_SESSION_TYPE=x11";
      After = [ "voxtype.service" ];
      PartOf = [ "voxtype.service" ];
    };
    Service = {
      ExecStart = "${talk}/bin/wnix-talk";
      Environment = "PATH=${lib.makeBinPath [ voxtype ]}";
      Restart = "on-failure";
      RestartSec = 3;
    };
  };
}
