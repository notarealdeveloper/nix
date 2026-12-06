{ plasmaPkgs }:

plasmaPkgs.kdePackages.plasma-workspace.overrideAttrs (old: {
  pname = "qde-plasma-workspace";
  patches = old.patches ++ [ ./qde-plasma.patch ];
})
