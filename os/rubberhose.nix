{ config, lib, pkgs, ... }:

let
  version = "unstable-2026-12-12";
  src = pkgs.fetchFromGitHub {
    owner = "old-world-code";
    repo = "rubberhose";
    rev = "f2e295699ec9bb3ad01b35e14aa3d154913a741e";
    hash = "sha256-Gtl60XEEmBPuzUwnYvYs7Z/L17SyQXZxzhBDiQuv0XM=";
  };

  hose = pkgs.stdenv.mkDerivation {
    pname = "rubberhose";
    inherit version src;

    nativeBuildInputs = with pkgs; [ makeWrapper pkg-config ];
    buildInputs = [ pkgs.openssl ];
    dontConfigure = true;

    makeFlags = [ "PREFIX=${placeholder "out"}" ];
    postInstall = ''
      wrapProgram "$out/bin/hose" --prefix PATH : ${lib.makeBinPath [ pkgs.e2fsprogs pkgs.cryptsetup ]}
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
