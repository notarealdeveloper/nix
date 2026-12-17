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
  prebuilt = kernel.overrideAttrs (old: {
    phases = [ "installPhase" ];
    # Kbuild's host tools may still point at a previous system's loader and libraries.
    nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.autoPatchelfHook ];
    buildInputs = with pkgs; [ elfutils openssl zlib stdenv.cc.cc.lib ];
    runtimeDependencies = [ pkgs.stdenv.cc.libc ];
    installPhase = ''
      mkdir -p "$out" "$modules" "$dev/lib/modules/${release}"
      cp "$src/bzImage" "$src/System.map" "$out/"
      cp -r "$src/lib" "$modules/"
      build="$dev/lib/modules/${release}/build"
      cp -r "$src/build" "$build"
      chmod -R u+w "$build"
      patchShebangs --build "$build/scripts"
      autoPatchelf "$build/scripts" "$build/tools"
      ln -s "$build/vmlinux" "$dev/vmlinux"
    '';
  });
in
lib.mkIf selected {
  specialisation.LD.configuration.boot.kernelPackages = lib.mkForce (pkgs.linuxPackagesFor prebuilt);
}
