{ kdePackages }:

let
  withBranding = package: patch: package.overrideAttrs (old: {
    pname = "qde-${old.pname}";
    patches = (old.patches or [ ]) ++ [ patch ];
  });
in
{
  workspace = withBranding kdePackages.plasma-workspace ./qde-plasma.patch;
  windowManager = withBranding kdePackages.kwin-x11 ./kwin-x11.patch;
  fileManager = withBranding kdePackages.dolphin ./dolphin.patch;
}
