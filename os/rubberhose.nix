{ config, lib, pkgs, ... }:

let
  version = "unstable-2026-12-12";
  src = pkgs.fetchFromGitHub {
    owner = "old-world-code";
    repo = "rubberhose";
    rev = "ee2f165bccc619e8ae15503574bf1053a534214f";
    hash = "sha256-at4Cicm0J2lynQIwJNeOE8zryJlkR65jK2sD3DtqL+k=";
  };

  hose = pkgs.stdenv.mkDerivation {
    pname = "rubberhose";
    inherit version src;

    nativeBuildInputs = with pkgs; [ makeWrapper pkg-config ];
    buildInputs = [ pkgs.bash pkgs.openssl ];
    dontConfigure = true;

    makeFlags = [ "PREFIX=${placeholder "out"}" ];
    postInstall = ''
      wrapProgram "$out/bin/hose" --prefix PATH : ${lib.makeBinPath [ pkgs.e2fsprogs pkgs.cryptsetup ]}
      wrapProgram "$out/bin/rubberhose" --prefix PATH : ${
        lib.makeBinPath [ pkgs.coreutils config.systemd.package pkgs.util-linux ]
      }
    '';
  };

  # Use the selected kernel's headers and toolchain for the external module.
  rubberhoseModule = config.boot.kernelPackages.callPackage (
    {
      stdenv,
      kernel,
      kernelModuleMakeFlags,
    }:
    stdenv.mkDerivation {
      pname = "rubberhose-kmod";
      inherit version src;

      nativeBuildInputs = kernel.moduleBuildDependencies;
      hardeningDisable = [ "pic" ];
      dontConfigure = true;

      makeFlags = kernelModuleMakeFlags ++ [
        "-C"
        "${kernel.dev}/lib/modules/${kernel.modDirVersion}/build"
      ];
      preBuild = ''
        makeFlagsArray+=("M=$PWD/kernel")
      '';
      buildFlags = [ "modules" ];
      installTargets = [ "modules_install" ];
      installFlags = [
        "INSTALL_MOD_PATH=${placeholder "out"}"
        "INSTALL_MOD_DIR=extra"
      ];
    }
  ) { };
in
{
  environment.systemPackages = [ hose ];
  boot.extraModulePackages = [ rubberhoseModule ];
  boot.kernelModules = [ "nbd" "rubberhose" ];
}
