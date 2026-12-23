{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  makeWrapper,
  # Runtime libraries required by the bundled Qt 6 application and its plugins
  libglvnd,
  mesa,
  libdrm,
  libva,
  libpulseaudio,
  pipewire,
  libkrb5,
  zlib,
  zstd,
  brotli,
  glib,
  dbus,
  freetype,
  fontconfig,
  libxkbcommon,
  wayland,
  libX11,
  libxcb,
  libxcb-cursor,
  libxcb-util,
  libxcb-image,
  libxcb-keysyms,
  libxcb-render-util,
  libxcb-wm,
  gtk3,
  pango,
  atk,
  cairo,
  gdk-pixbuf,
  harfbuzz,
  # Runtime CLI tools used by FDM
  ffmpeg,
  bubblewrap,
  xdg-utils,
}:

let
  runtimeLibs = [
    stdenv.cc.cc.lib
    libglvnd
    mesa
    libdrm
    libva
    libpulseaudio
    pipewire
    libkrb5
    zlib
    zstd
    brotli
    glib
    dbus
    freetype
    fontconfig
    libxkbcommon
    wayland
    libX11
    libxcb
    libxcb-cursor
    libxcb-util
    libxcb-image
    libxcb-keysyms
    libxcb-render-util
    libxcb-wm
    gtk3
    pango
    atk
    cairo
    gdk-pixbuf
    harfbuzz
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "free-download-manager";
  version = "6.37.0.7199";

  src = fetchurl {
    # Versioned official package from FDM's Debian repository. Do not use the
    # moving /6/latest/ URL here.
    url = "https://debrepo.freedownloadmanager.org/pool/main/f/freedownloadmanager/freedownloadmanager_${finalAttrs.version}_amd64.deb";
    hash = "sha256-cxPrK6cJbfULF1GQSQJN9wL57vCTOJ22C8Y6Z1O4+mA=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    makeWrapper
  ];

  buildInputs = runtimeLibs;

  dontConfigure = true;
  dontBuild = true;

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x "$src" .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec $out/bin $out/share
    cp -a opt/freedownloadmanager $out/libexec/freedownloadmanager

    # Only FDM's sqlite backend is used. Drop the remaining Qt SQL plugins so
    # the package does not depend on optional/unfree database client libraries.
    rm -f $out/libexec/freedownloadmanager/plugins/sqldrivers/libqsql{ibase,mimer,mysql,oci,odbc,psql}.so

    install -Dm644 $out/libexec/freedownloadmanager/icon.png \
      $out/share/icons/hicolor/256x256/apps/free-download-manager.png
    install -Dm644 ${./free-download-manager.desktop} \
      $out/share/applications/free-download-manager.desktop
    install -Dm644 ${./org.freedownloadmanager.manager.metainfo.xml} \
      $out/share/metainfo/org.freedownloadmanager.manager.metainfo.xml

    runHook postInstall
  '';

  postFixup = ''
    makeWrapper $out/libexec/freedownloadmanager/fdm $out/bin/free-download-manager \
      --set QT_QPA_PLATFORM_PLUGIN_PATH "$out/libexec/freedownloadmanager/plugins/platforms" \
      --prefix QT_PLUGIN_PATH : "$out/libexec/freedownloadmanager/plugins" \
      --prefix QML2_IMPORT_PATH : "$out/libexec/freedownloadmanager/qml" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
      --prefix PATH : "${
        lib.makeBinPath [
          ffmpeg
          bubblewrap
          xdg-utils
        ]
      }" \
      --run ${lib.escapeShellArg ''
        systemConfig="''${FDM_SYSTEM_CONFIG:-/etc/free-download-manager/settings.ini}"
        if [ -f "$systemConfig" ]; then
          case "$systemConfig" in
            /*) ;;
            *) systemConfig="$PWD/$systemConfig" ;;
          esac
          if [ -n "''${XDG_DATA_HOME:-}" ]; then
            dataHome="$XDG_DATA_HOME"
          elif [ -n "''${HOME:-}" ]; then
            dataHome="$HOME/.local/share"
          else
            dataHome=""
          fi
          if [ -n "$dataHome" ]; then
            dataDir="$dataHome/Softdeluxe/Free Download Manager"
            target="$dataDir/settings.ini"
            mkdir -p "$dataDir"
            if [ ! -L "$target" ] && [ -e "$target" ]; then
              mv -f "$target" "$target.bak"
            fi
            ln -sfn "$systemConfig" "$target"
          fi
        fi
      ''}
    ln -s free-download-manager $out/bin/fdm
  '';

  meta = {
    description = "Powerful modern download accelerator and organizer";
    homepage = "https://www.freedownloadmanager.org/";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "free-download-manager";
    platforms = [ "x86_64-linux" ];
  };
})
