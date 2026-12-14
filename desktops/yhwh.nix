{ lib, buildNpmPackage, fetchFromGitHub, fetchNpmDeps, makeWrapper, copyDesktopItems
, makeDesktopItem, nodejs, electron }:

let
  inherit ((import ./defaults.nix { inherit lib; }).apps.yhwh) command desktopId icon name;
in
buildNpmPackage (finalAttrs: {
  pname = "yhwh-desktop";
  version = "0.3.0-unstable-2026-12-06";

  src = fetchFromGitHub {
    owner = "yhwhs-sacred-landfill";
    repo = "yhwh-monolith";
    rev = "f00d585c6e625c81f79aa24c42ac20b7e3d16044";
    hash = "sha256-n3E03wRYL9glP6i1qC2FPYGYPH9MKwRDCXTKb3DY4tw=";
  };

  npmRoot = "src";
  npmDeps = fetchNpmDeps {
    inherit (finalAttrs) src;
    sourceRoot = "source/src";
    hash = "sha256-O95mn0dIu7EgYeHyx8Ny58KnicP1XFj9cjKKvnBFj6Y=";
  };

  nativeBuildInputs = [ makeWrapper copyDesktopItems ];
  env = {
    ELECTRON_SKIP_BINARY_DOWNLOAD = "1";
    PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";
    npm_config_build_from_source = "true";
  };

  # Electron falls back to ~/Videos when XDG Videos is set to home.
  postPatch = ''
    substituteInPlace src/yhwh-default/app/screen-recorder.cjs \
      --replace-fail "app.getPath('videos')" "(process.env.yhwh_recordings_directory || app.getPath('home'))"
  '';

  buildPhase = ''
    runHook preBuild
    node src/tools/build.cjs default
    npm --prefix src prune --omit=dev --no-save --ignore-scripts
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    app="$out/lib/yhwh"
    mkdir -p "$app/include" "$app/src" "$app/var/tmp/yhwh"
    cp -r bin etc lib mnt share usr "$app/"
    cp include/{user,root}.jpg "$app/include/"
    cp -r src/{lib,tools,yhwh-default,package.json} "$app/src/"
    cp -r src/node_modules "$app/src/"
    cp -r var/tmp/yhwh/default "$app/var/tmp/yhwh/"

    makeWrapper ${lib.getExe nodejs} "$out/bin/${command}" \
      --add-flags "$app/src/tools/yhwh-default.cjs" \
      --set YHWH_ELECTRON ${lib.getExe electron} \
      --set YHWH_DESKTOP_FLAVOR installed \
      --unset ELECTRON_RUN_AS_NODE --unset YHWH_TAB

    install -Dm644 "share/icons/hicolor/scalable/apps/${icon}.svg" \
      "$out/share/icons/hicolor/scalable/apps/${icon}.svg"

    runHook postInstall
  '';

  desktopItems = [
    (makeDesktopItem {
      name = lib.removeSuffix ".desktop" desktopId;
      desktopName = name;
      comment = "It is what it is.";
      exec = "${command} --desktop-launch";
      inherit icon;
      categories = [ "Utility" "TextEditor" ];
      startupWMClass = "yhwh";
    })
  ];

  doInstallCheck = true;
  installCheckPhase = ''
    "$out/bin/${command}" --version
    node -e 'require(process.argv[1])' "$out/lib/yhwh/src/node_modules/node-pty"
    node -e 'require(process.argv[1]).books("sinai").catch(error => { console.error(error); process.exitCode = 1; })' \
      "$out/lib/yhwh/src/yhwh-default/app/worlds.cjs"
  '';

  meta = {
    description = "YHWH's desktop workspace and editor";
    homepage = "https://github.com/yhwhs-sacred-landfill/yhwh-monolith";
    mainProgram = command;
    platforms = lib.platforms.linux;
  };
})
