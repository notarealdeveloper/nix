#########################
### configuration.nix ###
#########################

{ pkgs, lib, config, ... }:

let

  # for help, see nixos-help or man nix.conf

  pythonWithPackages = python: python.withPackages (ps: with ps; [
    pip
    build
    pytest
    setuptools
    cython
    twine

    ipython
    sly
    curio

    requests
    beautifulsoup4
    selenium
    yt-dlp

    numpy
    sympy
    editdistance
    scipy
    pandas
    matplotlib
    pycairo
    pyqt6
    seaborn
    scikit-learn
    h5py
    pillow
    lz4

    google-auth-oauthlib
    google-api-python-client
    geoip2
  ]);

  pythonWithoutPackages = python: python.withPackages (ps: with ps; [
    pip
    build
    pytest
    setuptools
    requests
    ipython
  ]);

  python313 = pythonWithPackages pkgs.python313;
  python314 = pythonWithPackages pkgs.python314;
  python314FreeThreading = pythonWithPackages pkgs.python314FreeThreading;
  #python315FreeThreading = pythonWithPackages pkgs.python315FreeThreading;

  cDevelopmentLibraries = with pkgs; [
    bzip2
    curl
    elfutils
    expat
    gdbm
    libffi
    libjpeg_turbo
    libpng
    libuuid
    libxml2
    ncurses
    openssl
    pcre2
    python314.python
    readline
    sqlite
    tk
    xz
    zlib
    zstd
  ];

  pkgConfigDirs = [ "/lib/pkgconfig" "/share/pkgconfig" ];
  systemPkgConfigPath = lib.concatMapStringsSep ":" (dir: "/run/current-system/sw${dir}") pkgConfigDirs;
  systemPkgConfig = pkgs.pkg-config.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.makeWrapper ];
    # Use the live system profile even in shells that predate its activation.
    postFixup = old.postFixup + ''
      wrapProgram "$out/bin/pkg-config" --set-default PKG_CONFIG_LIBDIR ${lib.escapeShellArg systemPkgConfigPath}
    '';
  });

  muslGcc = pkgs.writeShellScriptBin "musl-gcc" ''
    unset CPATH LIBRARY_PATH
    exec ${lib.getExe pkgs.pkgsCross.musl64.stdenv.cc} "$@"
  '';

  bookFontPackages = with pkgs; [
    noto-fonts                  # hebrew, telugu, arabic, egypt, phoenician, imperial aramaic
    noto-fonts-cjk-sans         # chinese, japanese, korean
    noto-fonts-cjk-serif        # ibid
    noto-fonts-color-emoji      # obviously
    source-han-serif            # ibid
    culmus                      # hebrew
    unifont                     # i forget
    google-fonts                # ibid
    wqy_zenhei                  # cjk
    arphic-ukai                 # cjk
    arphic-uming                # cjk
    babelstone-han              # cjk
    dejavu_fonts                # standard
    liberation_ttf              # reasonable
    #roboto                     # DON'T UNCOMMENT THIS, IT FUCKS UP LIGHTDM
  ];

in

{

  imports = [
    ./configuration-stage-one.nix
    ./os/rubberhose.nix
  ];

  hardware.graphics.extraPackages = lib.optionals (config.networking.hostName == "turing") [
    pkgs.intel-media-driver
  ];

  console.keyMap = pkgs.writeText "us-caps-escape.map" ''
    include "${pkgs.kbd}/share/keymaps/i386/qwerty/us.map.gz"
    # Map 13 is Shift (1) + Control (4) + Alt (8). Send the CSI-u chord to Shaddai.
    keymaps 0-2,4-6,8-9,12-13
    keycode 58 = Escape
    # Keep Ctrl+Shift distinct from the unshifted control codes on a Linux VT.
    shift control keycode 18 = F72
    string F72 = "\033[101;6u"
    shift control keycode 48 = F73
    string F73 = "\033[98;6u"
    shift control keycode 33 = F74
    string F74 = "\033[102;6u"
    shift control alt keycode 19 = F70
    string F70 = "\033[114;8u"
    shift control alt keycode 21 = F71
    string F71 = "\033[121;8u"
  '';

  i18n.inputMethod.ibus.engines = with pkgs.ibus-engines; [
    libpinyin
    anthy
    hangul
    pinyin
  ];

  # cups
  services.printing.enable = true;

  # intune for work
  # services.intune.enable = true;

  programs.java = {
    enable = true;
    package = pkgs.jdk17;
  };

  # system
  environment.systemPackages =

    with pkgs; [


    # python
    (lib.hiPrio python314) # prefer the full environment over the bootstrap Python
    python315FreeThreading
    python313
    uv

    # unix
    # pcre
    acpi
    plocate
    git-filter-repo # tbrncl

    # mail
    msmtp
    mailutils

    # formats
    cpio
    pigz
    qpdf # for zlib-flate
    dos2unix

    # build
    nasm
    bison
    flex
    clang
    muslGcc
    meson
    ccache
    gnum4
    autoconf
    automake
    cmake
    #cachix

    # debug
    iw
    gdb
    xev
    iotop
    strace
    ltrace
    ethtool
    binwalk
    powertop
    patchelf
    nvme-cli
    dmidecode
    tesseract
    aircrack-ng
    universal-ctags
    witr # witr = why is this running
    busybox

    pinentry-tty
    pinentry-curses

    # matplotlib agg non-interactive bullshit
    cairo
    mesa
    libglvnd
    qt6.qtbase

    # satan
    system-config-printer

    # x11 libs
    libX11
    libXext
    libXrender
    libXrandr
    libxcb
    libxkbcommon
    xcbutil
    xcbutilimage
    xcbutilkeysyms
    xcbutilrenderutil
    xcbutilwm
    xinit
    xeyes
    xhost
    libX11
    libxcb
    libXau
    libXdmcp
    libXext
    libXrender

    #bpftrace
    #bpftools
    #bcc

    # doc
    man-pages-posix

    # sec
    foremost
    thc-secure-delete

    # net
    nmap
    socat
    sshfs
    openvpn
    tcpdump
    arp-scan
    net-tools
    expressvpn
    mullvad
    #aws-cvpn   # I WANT THIS BUT BUILD EEZ BROKE

    # tor
    tor
    torsocks
    tor-browser

    # virt
    qemu
    docker
    docker-buildx
    docker-client

    # fun
    sl
    sl2
    figlet
    toilet
    xcowsay
    cmatrix
    fastfetch
    asciiquarium
    espeak
    espeak-ng

    # tty
    ghostty
    bat
    highlight
    glow
    rlwrap

    # tty image previews in ranger
    ueberzugpp    # works
    w3m           # doesn't seem to
    enlightenment.terminology
    lsix

    # mid-level
    glib
    zlib
    stdenv.cc.cc.lib   # provides libstdc++.so.6 which wheels often need
    imagemagick
    netpbm
    freetype
    glib
    dbus
    sqlcipher
    openai-whisper

    # fonts for the book
  ] ++ bookFontPackages ++ [
    pango                       # παν語
    pandoc                      # obviously
    fontconfig                  # ibid
    fontforge-gtk               # ibid
    font-manager                # editing fonts

    # the book
    lua
    texmaker
    texlab
    texliveFull
    ghostscript
    epubcheck
    foliate
    #calibre
    wineWow64Packages.stable
    winetricks

    # codex
    llm-agents.chatgpt
    chatgpt-cli
    bubblewrap
    ruby

    # phone
    # adbfs-rootless
    androidenv.androidPkgs.platform-tools
    avahi
    scrcpy
    better-adb-sync

    # desktop
    eog
    zenity
    glib.dev
    qview
    geeqie
    meld
    gimp
    ghex
    gedit
    pinta
    conky
    guake
    mupdf
    evince
    baobab
    nushell
    firefox
    dropbox
    opencloud
    opencloud-desktop
    silverbullet
    silverbullet-cli
    gparted
    parallel
    vbindiff
    lazpaint
    inkscape
    obsidian
    xournalpp
    zed-editor
    geckodriver
    chromedriver
    poppler-utils
    transmission_4-gtk
    ffmpegthumbnailer
    libreoffice-stable

    # git
    git
    gitkraken
    github-desktop

    # editors
    vscode
    zed-editor-fhs
    zod

    # themes
    mint-themes
    numix-icon-theme-circle

    # video
    vlc
    mpv # --vo=kitty or --vo=tct for terminal playback
    ffmpeg-full
    kdePackages.kdenlive
    simplescreenrecorder
    rnnoise-plugin

    # social
    wechat
    karere # whatsapp client like wasistlos
    zoom-us
    discord
    slack

    # games
    # stepmania

    # There will come a day when you feel crushed by the burden of modern life, and your bright spirit will fade before a growing emptiness. When that happens, my child, you'll be ready for this gift.
    # ancestral

    # nix
    nix-bash-completions
    nix-prefetch-github
    dconf2nix

    # work
    glab
    awscli2
    teams-for-linux
    gitlab-ci-local
    gitlab-container-registry
    # intune-portal

    # ports
    weatherspect
    (pkgs.perl.withPackages (ps: with ps; [
      TermAnimation
      JSON
      LWP
    ]))

    # Tools and libraries used when building Python upstream
    systemPkgConfig
    zlib
    openssl
    bzip2
    xz
    zstd
    libffi
    readline
    ncurses
    gdbm
    sqlite
    libuuid
    tk
    tcl

    # for fuse google drive mount
    rclone
    fuse3

    # tensorflow
    bazel
    bazelisk

    # raw binary machine code overlay ftw
    noelf

    # for sudocode
    bc        # In the beginning
    gfortran  # Fortran. (1957). John Backus and his team at IBM.
    gnucobol  # Cobol. (1959). Designed by the CODASYL committee, partly based on Grace Hopper's FLOW-MATIC language.
    clisp     # Lisp. (1956 to 1960). John McCarthy developed the basics during a summer AI research project.
    guile     # Scheme. (1975). Guy Steele and Gerald Sussman, the "Lambda the Ultimate" papers.
    rustc     # Rust. (2006 to 2015). Graydon Hoare created Rust in 2006, Mozilla sponsored it in 2009. Released 2012. Stable 2015.
    ghc       # Haskell
    #idris    # Dependent types (now dead)
    idris2    # Dependenter types
    lean4     # The Highest

    nodejs    # Mistakes were made
    exiftool  # Why is this here?

    # remote lord access
    tailscale

    # wnix
    cdrtools
  ] ++ map lib.getDev cDevelopmentLibraries;

  environment.pathsToLink = pkgConfigDirs;
  environment.profileRelativeSessionVariables.PKG_CONFIG_PATH = pkgConfigDirs;
  environment.sessionVariables = {
    CPATH = lib.makeIncludePath cDevelopmentLibraries;
    LIBRARY_PATH = lib.makeLibraryPath cDevelopmentLibraries;
  };

  fonts = {

    packages = bookFontPackages;

    fontconfig = {
      enable = true;
      defaultFonts = {
        serif = [ "Noto Serif" ];
        sansSerif = [ "Noto Sans" ];
        monospace = [ "Noto Sans Mono" ];
        emoji = [ "Noto Color Emoji" ];
      };
    };

  };
  services.tor.enable = true;
  services.tor.client.enable = true;

  # for adb over wifi
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };

  #boot.kernel.sysctl = {
  #  "net.core.bpf_jit_enable" = 1;
  #  "kernel.unprivileged_bpf_disabled" = 0; # set to 0 if you want unprivileged bpf
  #};

  xdg = {
    menus.enable = true;
    mime.enable = true;
    icons.enable = true;
  };

  environment.etc."sendmail".source = "${pkgs.msmtp}/bin/msmtp";
  environment.variables.SENDMAIL = "${pkgs.msmtp}/bin/msmtp";

  programs.msmtp = {
    enable = true;
    setSendmail = true;

    accounts = {
      default = {
        host = "smtp.gmail.com";
        port = 587;

        auth = true;
        tls = true;
        tls_starttls = true;
        tls_trust_file = "/etc/ssl/certs/ca-bundle.crt";

        user = "letshaveanadventure@gmail.com";
        from = "letshaveanadventure@gmail.com";
        passwordeval = "cat /home/jason/.auth-is-serious-guys-cmon";
      };
    };
  };

  # os virtualization
  virtualisation.docker.enable = true;

  # net
  networking.networkmanager.plugins = [ pkgs.networkmanager-openvpn ];
  programs.openvpn3.enable = true;
  services.expressvpn.enable = true;

  users.users.luna.packages = with pkgs; [ yt-dlp vlc ];

  programs.fuse.userAllowOther = true;

  networking.hosts = {
    #"167.172.219.109" = [ "fukkot" ];
  };
}
