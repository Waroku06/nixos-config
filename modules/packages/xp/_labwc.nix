{
  stdenv,
  fetchFromGitHub,
  fetchFromGitLab,
  gitMinimal,
  meson,
  ninja,
  pkg-config,
  wayland-scanner,
  wayland,
  wayland-protocols,
  xwayland,
  cairo,
  pango,
  glib,
  libxml2,
  libpng,
  librsvg,
  pixman,
  libdrm,
  libglvnd,
  libgbm,
  libinput,
  libxkbcommon,
  libxcb,
  libxcb-wm,
  libxcb-errors,
  libxcb-image,
  libxcb-render-util,
  systemd,
  seatd,
  hwdata,
  libdisplay-info,
  libliftoff,
  win4wineSrc,
}:
let
  # 与上游 wayland/upstream.env 一致。wlroots 和 libsfdo 作为静态子项目构建。
  wlroots = fetchFromGitLab {
    domain = "gitlab.freedesktop.org";
    owner = "wlroots";
    repo = "wlroots";
    rev = "cda69b696d65a53d5d5e75dfed059a3803e0d700";
    hash = "sha256-vKvMWRPPJ4PRKWVjmKKCdNSiqsQm+uQBoBnBUFElLNA=";
  };
  libsfdo = fetchFromGitLab {
    domain = "gitlab.freedesktop.org";
    owner = "vyivel";
    repo = "libsfdo";
    rev = "b3936ed9826375334dbbaa999e7216d1b36b445b";
    hash = "sha256-9jCfCIB07mmJ6aWQHvXaxYhEMNikUw/W1xrpmh6FKbo=";
  };
in
stdenv.mkDerivation {
  pname = "win4wine-labwc";
  version = "0.8.3";
  src = fetchFromGitHub {
    owner = "labwc";
    repo = "labwc";
    rev = "1fe4797a9d29b5094c9e38c336752d7f57ed593f";
    hash = "sha256-iOSPvg737YCtKFHHZy56N+JYqcyfUIguSZ3QQ0keb/E=";
  };
  nativeBuildInputs = [
    gitMinimal
    meson
    ninja
    pkg-config
    wayland-scanner
    hwdata
  ];
  buildInputs = [
    wayland
    wayland-protocols
    xwayland
    cairo
    pango
    glib
    libxml2
    libpng
    librsvg
    pixman
    libdrm
    libglvnd
    libgbm
    libinput
    libxkbcommon
    libxcb
    libxcb-wm
    libxcb-errors
    libxcb-image
    libxcb-render-util
    systemd
    seatd
    libdisplay-info
    libliftoff
  ];
  postPatch = ''
    cp -r ${wlroots} subprojects/wlroots
    cp -r ${libsfdo} subprojects/libsfdo
    chmod -R u+w subprojects
    git apply ${win4wineSrc}/wayland/patches/labwc/0001-win4wine.patch
    while read -r patch; do
      git apply --directory=subprojects/wlroots "${win4wineSrc}/wayland/patches/wlroots/$patch"
    done < ${win4wineSrc}/wayland/patches/wlroots/series
    git apply --directory=subprojects/wlroots ${./wlroots-shaped-opacity.patch}
    git apply --directory=subprojects/wlroots ${./wlroots-explicit-sync.patch}
    git apply --directory=subprojects/wlroots ${./wlroots-xwayland-randr.patch}
    git apply --directory=subprojects/wlroots ${./wlroots-xwayland-unmap-clear-minimized.patch}
    git apply ${./labwc-explicit-sync.patch}
    git apply ${./labwc-xp-dialog-focus.patch}
    git apply ${./labwc-fullscreen.patch}
    git apply ${./labwc-window-pid.patch}
    git apply ${./labwc-xwayland-viewport.patch}
    git apply ${./labwc-xp-dialog-background.patch}
    git apply ${./labwc-frame-map.patch}
  '';
  mesonFlags = [
    "--force-fallback-for=wlroots-0.18,libsfdo-basedir,libsfdo-desktop,libsfdo-icon"
    "-Dxwayland=enabled"
    "-Dman-pages=disabled"
    "-Dwlroots:werror=false"
    "-Dwlroots:xwayland=enabled"
    "-Dwlroots:backends=drm,libinput,x11"
    "-Dwlroots:renderers=gles2"
  ];
  mesonAutoFeatures = "auto";
}
