{ config, ... }:

let
  # Use the selected kernel's headers and toolchain for the external module.
  rubberhose = config.boot.kernelPackages.callPackage (
    {
      stdenv,
      fetchFromGitHub,
      kernel,
      kernelModuleMakeFlags,
    }:
    stdenv.mkDerivation {
      pname = "rubberhose-kmod";
      version = "unstable-2026-12-12";

      src = fetchFromGitHub {
        owner = "old-world-code";
        repo = "rubberhose";
        rev = "780e7284c65890f4236b944e041d177add01c6d7";
        hash = "sha256-ho7Ra297vDLlyRFbUlMAGqrWYn8ySF31vyHc/Ibnr0E=";
      };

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
  boot.extraModulePackages = [ rubberhose ];
  boot.kernelModules = [ "nbd" "rubberhose" ];
}
