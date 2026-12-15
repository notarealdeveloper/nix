{ hostName, linux }:
{ lib, pkgs, ... }:
let
  selected = builtins.pathExists "${linux}/host"
    && builtins.readFile "${linux}/host" == "${hostName}\n";
  release = lib.removeSuffix "\n" (builtins.readFile "${linux}/release");

  # Use nixpkgs' kernel metadata and module toolchain. The only phase
  # that runs copies the output of the separate Linux build.
  kernel = pkgs.linuxManualConfig {
    pname = "linux-ld";
    version = release;
    modDirVersion = release;
    src = linux;
    configfile = "${linux}/.config";
    allowImportFromDerivation = true;
    features = {
      efiBootStub = true;
      ia32Emulation = kernel.config.isYes "IA32_EMULATION";
    };
  };
  prebuilt = kernel.overrideAttrs (_: {
    phases = [ "installPhase" ];
    installPhase = ''
      mkdir -p "$out" "$modules" "$dev/lib/modules/${release}"
      cp "$src/bzImage" "$src/System.map" "$out/"
      cp -r "$src/lib" "$modules/"
      build="$dev/lib/modules/${release}/build"
      cp -r "$src/build" "$build"
      chmod -R u+w "$build"
      patchShebangs "$build/scripts"
      ln -s "$build/vmlinux" "$dev/vmlinux"
    '';
  });
in
lib.mkIf selected {
  specialisation.LD.configuration.boot.kernelPackages = lib.mkForce (pkgs.linuxPackagesFor prebuilt);
}
