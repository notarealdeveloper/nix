final: prev:

{
  sl2 = prev.callPackage ./sl2.nix { };

  noelf = prev.callPackage ./noelf.nix { };

  weatherspect = prev.callPackage ./weatherspect.nix { };

  ancestral = import ./ancestral.nix prev;
  ancestral-tty = final.ancestral.tty;

  wnix = prev.callPackage ./wnix/package.nix { };

  #kdePackages.kdenlive = prev.kdePackages.kdenlive.overrideAttrs (old: {
  #  nativeBuildInputs = (old.nativeBuildInputs or []) ++ [ final.makeWrapper ];
  #  postInstall = (old.postInstall or "") + ''
  #    wrapProgram $out/bin/kdenlive \
  #      --prefix LADSPA_PATH : ${final.rnnoise-plugin}/lib/ladspa
  #  '';
  #});

}
