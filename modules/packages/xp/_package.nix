{
  lib,
  stdenv,
  callPackage,
  fetchFromGitHub,
  pkgsCross,
  makeWrapper,
  pkg-config,
  python3,
  gobject-introspection,
  gdk-pixbuf,
  glib,
  librsvg,
  pango,
  lightdm,
  lightdm-gtk-greeter,
  gtk3,
  libxcb,
  libx11,
  libxcursor,
  libxext,
  pam,
  libxkbcommon,
  _7zz,
  brightnessctl,
  cabextract,
  cliphist,
  copyq,
  coreutils,
  curl,
  findutils,
  flameshot,
  fuzzel,
  pavucontrol,
  rofi,
  util-linux,
  xvfb-run,
  xterm,
  setxkbmap,
  xinput,
  xrandr,
  xset,
  xsetroot,
  wlr-randr,
  wireplumber,
  wl-clipboard,
  xclip,
  picom,
  dbus,
  xdg-utils,
  xdg-user-dirs,
  kitty,
  kdePackages,
  writeTextDir,
}:
let
  version = "0.17.0-unstable-2026-12-08";
  win4wineSrc = fetchFromGitHub {
    owner = "mikuta0407";
    repo = "win4wine";
    rev = "8fd73d15233e63d6c24a3d8a8600b1641f65c6c4";
    hash = "sha256-HZjesH+PZNyHoPiWHbN2llvxxMilBlaSp6igru9PDgQ=";
  };
  wine = callPackage ./_wine.nix { inherit win4wineSrc; };
  labwc = callPackage ./_labwc.nix { inherit win4wineSrc; };
  mingw = pkgsCross.mingw-msvcrt-i686.buildPackages;
  cursorConfig = writeTextDir "kcminputrc" ''
    [Mouse]
    cursorTheme[$i]=win4wine-xp
  '';
  python = python3.withPackages (
    ps: with ps; [
      pygobject3
      pycairo
      python-xlib
    ]
  );
  runtimePath = lib.makeBinPath [
    python
    brightnessctl
    cabextract
    cliphist
    copyq
    coreutils
    curl
    findutils
    fuzzel
    pavucontrol
    rofi
    util-linux
    xvfb-run
    xterm
    setxkbmap
    xinput
    xrandr
    xset
    xsetroot
    wlr-randr
    wireplumber
    wl-clipboard
    picom
    dbus
    xdg-utils
    xdg-user-dirs
    kitty
    kdePackages.kate
    (lib.getBin glib)
  ];
in
stdenv.mkDerivation {
  pname = "win4wine";
  inherit version;
  src = win4wineSrc;
  patches = [
    ./zh-cn.patch
    ./session-fixes.patch
    ./desktop-integration.patch
    ./desktop-apps.patch
    ./wayland-desktop.patch
  ];

  nativeBuildInputs = [
    gobject-introspection
    makeWrapper
    pkg-config
    mingw.gcc
    mingw.binutils
  ];
  buildInputs = [
    gdk-pixbuf
    glib
    pango
    gtk3
    lightdm
    libxcb
    libx11
    libxcursor
    libxext
  ];
  dontConfigure = true;
  dontStrip = true;
  passthru = {
    inherit wine labwc;
    desktopTools = [
      cliphist
      wlr-randr
      wl-clipboard
      xclip
    ];
    providedSessions = [
      "xp-shell"
      "xp-shell-wayland"
    ];
  };

  buildPhase = ''
    runHook preBuild
    substituteInPlace bridge-wm/build.sh \
      --replace-fail '[ ! -f /usr/include/xcb/xcb.h ]' '! pkg-config --exists xcb' \
      --replace-fail '[ -f /usr/include/X11/extensions/sync.h ]' 'pkg-config --exists xext x11'
    bash bridge-wm/build.sh
    i686-w64-mingw32-gcc -std=c11 -Wall -Wextra -Werror -O2 -municode -mwindows \
      ${./rundll32.c} -o .local/bridge/rundll32.exe
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    tree="$out/share/win4wine"
    mkdir -p "$tree/.local" "$out/bin" "$out/libexec/win4wine/bin" \
      "$out/share/"{xsessions,wayland-sessions,xgreeters}
    cp -r bridge-wm extract greeter prefix session wayland xp-explorer "$tree/"
    cp -r .local/bridge "$tree/.local/"
    install -m644 ${./open-with.py} "$tree/session/open-with.py"
    ln -s ${wine}/lib/wine/i386-windows/rundll32.exe "$tree/.local/bridge/rundll32-wine.exe"
    install -Dm644 LICENSE "$out/share/doc/win4wine/LICENSE"
    substituteInPlace "$tree/wayland/session.sh" \
      --replace-fail 'python3 "$root/session/supervisor.py" "$@"' '"$root/../../libexec/win4wine/run" _wayland-session'
    substituteInPlace "$tree/session/settings.py" \
      --replace-fail '/usr/bin/env python3' '${python}/bin/python3'
    patchShebangs "$tree/wayland/session.sh"
    # 锁屏通过 dlopen 加载 PAM 与 xkbcommon。
    wrapProgram "$tree/.local/bridge/xp-lock" \
      --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          pam
          libxkbcommon
        ]
      }"

    ln -s ${_7zz}/bin/7zz "$out/libexec/win4wine/bin/7z"
    runner="$out/libexec/win4wine/run"
    substitute ${./win4wine.sh} "$runner" \
      --replace-fail '@out@' "$out" \
      --replace-fail '@wine@' "${wine}/bin/wine" \
      --replace-fail '@labwc@' "${labwc}/bin/labwc" \
      --replace-fail '@cursorConfig@' '${cursorConfig}' \
      --replace-fail '@flameshot@' "${flameshot}/bin/flameshot"
    chmod +x "$runner"
    patchShebangs "$runner"
    makeWrapper "$runner" "$out/bin/win4wine" \
      --prefix PATH : "$out/bin:$out/libexec/win4wine/bin:${runtimePath}" \
      --prefix GI_TYPELIB_PATH : "$GI_TYPELIB_PATH" \
      --set GDK_PIXBUF_MODULE_FILE "${librsvg}/${gdk-pixbuf.binaryDir}/loaders.cache" \
      --set PYTHONDONTWRITEBYTECODE 1
    makeWrapper "${python}/bin/python3" "$out/libexec/win4wine/bin/win4wine-open-with" \
      --add-flags "$tree/session/open-with.py" \
      --prefix GI_TYPELIB_PATH : "$GI_TYPELIB_PATH" \
      --set GDK_PIXBUF_MODULE_FILE "${librsvg}/${gdk-pixbuf.binaryDir}/loaders.cache"
    makeWrapper "${python}/bin/python3" "$out/bin/win4wine-wine" \
      --add-flags "$tree/session/wine.py" \
      --set PYTHONDONTWRITEBYTECODE 1

    substitute session/xp-shell.desktop "$out/share/xsessions/xp-shell.desktop" \
      --replace-fail 'Exec=/usr/local/bin/xp-shell-session' "Exec=$out/bin/win4wine session" \
      --replace-fail "TryExec=$out/bin/win4wine session" "TryExec=$out/bin/win4wine" \
      --replace-fail 'DesktopNames=XP-Shell;' 'DesktopNames=XP-Shell-X11;XP-Shell;X-NIXOS-SYSTEMD-AWARE;'
    sed -i '/^Name=/a Name[zh_CN]=Windows XP 桌面（X11）' "$out/share/xsessions/xp-shell.desktop"
    sed -i '/^Comment=/a Comment[zh_CN]=使用 Wine 运行简体中文 Windows XP 桌面' "$out/share/xsessions/xp-shell.desktop"
    substitute session/xp-shell-wayland.desktop "$out/share/wayland-sessions/xp-shell-wayland.desktop" \
      --replace-fail 'Exec=/usr/local/bin/xp-shell-wayland-session' "Exec=$out/bin/win4wine wayland" \
      --replace-fail "TryExec=$out/bin/win4wine wayland" "TryExec=$out/bin/win4wine" \
      --replace-fail 'DesktopNames=XP-Shell;' 'DesktopNames=XP-Shell;X-NIXOS-SYSTEMD-AWARE;'
    sed -i '/^Name=/a Name[zh_CN]=Windows XP 桌面（Wayland）' "$out/share/wayland-sessions/xp-shell-wayland.desktop"
    sed -i '/^Comment=/a Comment[zh_CN]=使用 Wine 运行简体中文 Windows XP 桌面' "$out/share/wayland-sessions/xp-shell-wayland.desktop"

    makeWrapper "${python}/bin/python3" "$out/libexec/win4wine/xp-greeter" \
      --add-flags "$tree/greeter/xp-greeter.py" \
      --prefix PATH : "${lib.makeBinPath [ lightdm-gtk-greeter ]}" \
      --prefix XCURSOR_PATH : "/var/lib/win4wine/greeter/icons:/run/current-system/sw/share/icons" \
      --prefix GI_TYPELIB_PATH : "$GI_TYPELIB_PATH:${lightdm}/lib/girepository-1.0" \
      --set GDK_PIXBUF_MODULE_FILE "${librsvg}/${gdk-pixbuf.binaryDir}/loaders.cache" \
      --set PYTHONDONTWRITEBYTECODE 1
    substitute greeter/xp-greeter.desktop "$out/share/xgreeters/xp-greeter.desktop" \
      --replace-fail 'Exec=/usr/local/share/win4wine/greeter/code/xp-greeter.py' \
        "Exec=$out/libexec/win4wine/xp-greeter"
    runHook postInstall
  '';

  meta = {
    description = "Windows XP 桌面，使用 Win4Wine 和简体中文 XP 安装介质";
    homepage = "https://github.com/mikuta0407/win4wine";
    license = lib.licenses.lgpl21Plus;
    mainProgram = "win4wine";
    platforms = [ "x86_64-linux" ];
  };
}
