# Build from the repo root with nix-build overlay/examples -A sayhi.
{ pkgs ? import <nixpkgs> { } }:

let
  inherit (pkgs) bash coreutils stdenv;
  inherit (stdenv.hostPlatform) system;
in
rec {

  hi = stdenv.mkDerivation {
    name = "hi";
    phases = [ "installPhase" ];
    installPhase = ''
      mkdir -p "$out"
      echo "Hello World!" > "$out/file"
    '';
  };

  sayhi = stdenv.mkDerivation {
    name = "sayhi";
    phases = [ "installPhase" ];
    installPhase = ''
      mkdir -p "$out/bin"
      cat > "$out/bin/sayhi" <<'EOF'
      #!${bash}/bin/bash
      exec ${coreutils}/bin/cat "${hi}/file"
      EOF
      chmod +x "$out/bin/sayhi"
    '';
  };

  bye = derivation {
    name = "bye";
    inherit system;
    builder = "${bash}/bin/bash";
    args = [ "-c" ''
      export PATH="${coreutils}/bin"
      mkdir -p "$out"
      echo "Goodbye World, I'm moving to Nix!" > "$out/file"
    '' ];
  };

  saybye = derivation {
    name = "saybye";
    inherit system;
    builder = "${bash}/bin/bash";
    args = [ "-c" ''
      export PATH="${coreutils}/bin"
      mkdir -p "$out/bin"
      cat > "$out/bin/saybye" <<'EOF'
      #!${bash}/bin/bash
      exec ${coreutils}/bin/cat "${bye}/file"
      EOF
      chmod +x "$out/bin/saybye"
    '' ];
  };

}
