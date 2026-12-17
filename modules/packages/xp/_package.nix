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
  iproute2,
  shared-mime-info,
  pavucontrol,
  rofi,
  util-linux,
  xvfb-run,
  xwayland,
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
  writeShellScriptBin,
}:
let
  version = "0.20.0-unstable-2026-12-17";
  win4wineSrc = fetchFromGitHub {
    owner = "mikuta0407";
    repo = "win4wine";
    rev = "b9f0097fd74fc2e861b8bb32a64d1254313ecbb1";
    hash = "sha256-C0mjsFsFvpEBih3P2TUBoXa+11HF9Q6Ayy8A3SqBJ/c=";
  };
  # 上游已改用 w4w，简体中文介质提取和前缀升级仍使用原版 Python 脚本。
  setupSrc = fetchFromGitHub {
    owner = "mikuta0407";
    repo = "win4wine";
    rev = "c7bae378ea886ce664321663095ac3b873abec70";
    hash = "sha256-QqvUdd3m/qSqjW0iFhG6twl4NNi6OJFFSPX294NonfQ=";
  };
  patches = [
    ./zh-cn.patch
    ./nixos-desktop.patch
    ./taskbar.patch
  ];
  wine = callPackage ./_wine.nix { inherit win4wineSrc; };
  labwc = callPackage ./_labwc.nix { inherit win4wineSrc; };
  # 两套 MinGW 的 setup hook 会混用库路径，分别指定对应架构的线程库。
  mingwCompiler =
    cross:
    let
      cc = "${cross.stdenv.cc.targetPrefix}gcc";
    in
    writeShellScriptBin cc ''
      exec ${cross.buildPackages.gcc}/bin/${cc} -L${lib.getLib cross.windows.mcfgthreads}/lib "$@"
    '';
  networkPolicy = ''
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
     "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
    <policyconfig>
      <action id="org.win4wine.network">
        <description>Repair a network connection from XP's Network Connections</description>
        <description xml:lang="ja">XP の [ネットワーク接続] からネットワーク接続を修復します</description>
        <description xml:lang="zh_CN">从 XP 的“网络连接”修复网络连接</description>
        <message>Authentication is required to repair a network connection</message>
        <message xml:lang="ja">ネットワーク接続を修復するには認証が必要です</message>
        <message xml:lang="zh_CN">修复网络连接需要身份验证</message>
        <defaults>
          <allow_any>no</allow_any>
          <allow_inactive>no</allow_inactive>
          <allow_active>auth_admin_keep</allow_active>
        </defaults>
        <annotate key="org.freedesktop.policykit.exec.path">$out/libexec/win4wine/win4wine-network</annotate>
      </action>
    </policyconfig>
  '';
  cursorConfig = writeTextDir "kcminputrc" ''
    [Mouse]
    cursorTheme[$i]=win4wine-xp
  '';
  python = python3.withPackages (ps: [ ps.pygobject3 ]);
  testPython = python3.withPackages (ps: [ ps.python-xlib ]);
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
  inherit version patches;
  src = win4wineSrc;
  prePatch = ''
    mkdir -p extract xp-explorer/scripts
    cp ${setupSrc}/extract/*.py extract/
    cp ${setupSrc}/prefix/*.py prefix/
    cp ${setupSrc}/xp-explorer/scripts/*.py xp-explorer/scripts/
    chmod u+w extract/*.py prefix/*.py xp-explorer/scripts/*.py
  '';

  nativeBuildInputs = [
    gobject-introspection
    makeWrapper
    pkg-config
    (mingwCompiler pkgsCross.mingw-msvcrt-i686)
    (mingwCompiler pkgsCross.mingw-msvcrt-x86_64)
    pkgsCross.mingw-msvcrt-i686.buildPackages.binutils
    python3
  ];
  buildInputs = [
    gdk-pixbuf
    glib
    pango
    gtk3
    libxcb
    libx11
    libxcursor
    libxext
  ];
  dontConfigure = true;
  dontStrip = true;
  passthru = {
    inherit wine labwc;
    tests.prepare-shutdown = stdenv.mkDerivation {
      name = "win4wine-prepare-shutdown";
      nativeBuildInputs = [ dbus ];
      dontUnpack = true;
      installPhase = ''
        dbus-run-session --config-file=${dbus}/share/dbus-1/session.conf -- \
          ${python}/bin/python3 ${./test-prepare-shutdown.py} ${./prepare-shutdown.py}
        touch "$out"
      '';
    };
    tests.xwayland-shape = stdenv.mkDerivation {
      name = "win4wine-xwayland-shape";
      src = win4wineSrc;
      patches = [ ./wayland-compositor-test.patch ];
      nativeBuildInputs = [
        wlr-randr
        xwayland
        xvfb-run
        testPython
      ];
      dontConfigure = true;
      dontBuild = true;
      installPhase = ''
        export HOME="$TMPDIR" LABWC=${labwc}/bin/labwc
        # 让释放后的 surface 更容易暴露出来，仅在测试中改变分配器行为。
        export MALLOC_PERTURB_=91 GLIBC_TUNABLES=glibc.malloc.tcache_count=0
        W4W_TEST_SHAPE_REMAP=1 xvfb-run -a -s '-screen 0 1600x1000x24' python3 tests/wayland_compositor.py
        W4W_TEST_TASKBAR=1 xvfb-run -a -s '-screen 0 1600x1000x24' python3 tests/wayland_compositor.py
        touch "$out"
      '';
    };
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
    # 固定 dlopen 的库路径，覆盖 greeter、锁屏、授权窗口和账户助手。
    substituteInPlace greeter/ldm.c \
      --replace-fail '"liblightdm-gobject-1.so.0"' '"${lib.getLib lightdm}/lib/liblightdm-gobject-1.so.0"'
    substituteInPlace greeter/lockpam.c \
      --replace-fail '"libpam.so.0"' '"${lib.getLib pam}/lib/libpam.so.0"'
    substituteInPlace greeter/xp-lock.c greeter/xwin.c \
      --replace-fail '"libxkbcommon.so.0"' '"${lib.getLib libxkbcommon}/lib/libxkbcommon.so.0"'
    substituteInPlace greeter/permission.c session/supervisor.c \
      --replace-fail /usr/lib/polkit-1/polkit-agent-helper-1 /run/current-system/sw/lib/polkit-1/polkit-agent-helper-1
    substituteInPlace session/settings.c session/network-root.c \
      --replace-fail /usr/local/libexec/win4wine-network "$out/libexec/win4wine/win4wine-network"
    substituteInPlace session/network-root.c \
      --replace-fail '"/usr/sbin/ip", "/usr/bin/ip", "/sbin/ip", "/bin/ip"' '"${iproute2}/bin/ip"'

    substituteInPlace bridge-wm/build.sh \
      --replace-fail '[ ! -f /usr/include/xcb/xcb.h ] || [ ! -f /usr/include/xcb/randr.h ]' '! pkg-config --exists xcb xcb-randr' \
      --replace-fail '[ -f /usr/include/X11/extensions/sync.h ]' 'pkg-config --exists xext x11'
    bash bridge-wm/build.sh
    runHook postBuild
  '';

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    substituteInPlace tests/linux_apps.py --replace-fail /usr/share/mime ${shared-mime-info}/share/mime
    python3 tests/linux_apps.py
    python3 tests/greeter_session.py
    substituteInPlace tests/dpi_settings.py --replace-fail libxcb.so.1 ${lib.getLib libxcb}/lib/libxcb.so.1
    ${xvfb-run}/bin/xvfb-run -a ${testPython}/bin/python3 tests/dpi_settings.py
    # 模拟从只读的上一个 Nix store 版本升级。
    PYTHONPATH=prefix python3 - <<'PY'
    from pathlib import Path
    from extras import install_helper
    helper = Path(".local/bridge/xptray.exe")
    target = Path("old-helper.exe")
    target.write_bytes(b"old")
    target.chmod(0o555)
    install_helper(helper, target)
    assert target.read_bytes() == helper.read_bytes() and target.stat().st_mode & 0o100
    PY
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    tree="$out/share/win4wine"
    mkdir -p "$tree/.local" "$out/bin" "$out/libexec/win4wine/bin" \
      "$out/share/"{xsessions,wayland-sessions,xgreeters,polkit-1/actions}
    cp -r --parents extract/*.py prefix/*.py prefix/xp-explorer.exe.manifest \
      session/session_settings.py wayland/session.sh wayland/labwc xp-explorer/scripts "$tree/"
    cp -r .local/bridge "$tree/.local/"
    bridge="$tree/.local/bridge"
    mv "$bridge/win4wine-network" "$out/libexec/win4wine/"
    rm "$bridge/"{welcome-render,ros-render,w7-render,w2k-render}
    install -m644 ${./open-with.py} "$tree/session/open-with.py"
    install -m644 ${./prepare-shutdown.py} "$tree/session/prepare-shutdown.py"
    install -Dm644 LICENSE "$out/share/doc/win4wine/LICENSE"
    substituteInPlace "$tree/wayland/session.sh" \
      --replace-fail '"$root/.local/bridge/supervisor" "$@"' '"$root/../../libexec/win4wine/run" _wayland-session'
    cat > "$out/share/polkit-1/actions/org.win4wine.network.policy" <<EOF
    ${networkPolicy}
    EOF
    patchShebangs "$tree/wayland/session.sh"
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
    ln -s "$bridge/win4wine-wine" "$out/bin/win4wine-wine"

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

    makeWrapper "$bridge/xp-greeter" "$out/libexec/win4wine/xp-greeter" \
      --prefix PATH : "${lib.makeBinPath [ lightdm-gtk-greeter ]}" \
      --prefix XCURSOR_PATH : "/var/lib/win4wine/greeter/icons:/run/current-system/sw/share/icons" \
      --set GDK_PIXBUF_MODULE_FILE "${librsvg}/${gdk-pixbuf.binaryDir}/loaders.cache"
    substitute greeter/xp-greeter.desktop "$out/share/xgreeters/xp-greeter.desktop" \
      --replace-fail 'Exec=/usr/local/libexec/win4wine-xp-greeter' \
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
