{
  fetchFromGitHub,
  gitMinimal,
  lib,
  wineWow64Packages,
  win4wineSrc,
}:
let
  wine = wineWow64Packages.minimal.override {
    wineRelease = "stable";
    gettextSupport = true;
    fontconfigSupport = true;
    alsaSupport = true;
    pulseaudioSupport = true;
    gstreamerSupport = true;
    openglSupport = true;
    tlsSupport = true;
    dbusSupport = true;
    cupsSupport = true;
    udevSupport = true;
    x11Support = true;
    xineramaSupport = true;
  };
in
wine.overrideAttrs (old: {
  pname = "win4wine-wine";
  version = "11.0";
  src = fetchFromGitHub {
    owner = "wine-mirror";
    repo = "wine";
    # wine/upstream.env in Win4Wine
    rev = "db11d0fe6a169c457e23d007e20404643d067aa8";
    hash = "sha256-3jJ2paulqgMLyLR8g5bxwJuuusAMZSrnw+X+nFhYt+c=";
  };
  patches = [ ];
  nativeBuildInputs = old.nativeBuildInputs ++ [
    gitMinimal
  ];
  postPatch = ''
    while read -r patch; do
      git apply "${win4wineSrc}/wine/patches/$patch"
    done < ${win4wineSrc}/wine/patches/series
    git apply ${./wine-z-recycle.patch}
    git apply ${./wine-x11-surface-shape.patch}
    git apply ${./wine-x11-child-presentation.patch}
    git apply ${./wine-xp-animation-fix.patch}
  '';
  configureFlags =
    old.configureFlags
    ++ [
      "--disable-tests"
      "--without-wayland"
    ]
    ++ map (n: "--disable-d3dx9_${toString n}") (lib.range 24 43)
    ++ map (n: "--disable-d3dx10_${toString n}") (lib.range 33 43)
    ++ map (n: "--disable-d3dcompiler_${toString n}") (
      lib.range 33 42
      ++ [
        46
        47
      ]
    );
  # 即使缺少这些依赖 Wine 也会构建成功，按上游 wine/build.sh 检查功能。
  postConfigure = (old.postConfigure or "") + ''
    grep -q "^#define SONAME_LIBCUPS" include/config.h
    grep -q "^#define SONAME_LIBXCOMPOSITE" include/config.h
    grep -q "^PULSE_LIBS = .*-lpulse" Makefile
    grep -q "^GSTREAMER_LIBS = .*-lgstreamer" Makefile
  '';
  postInstall = old.postInstall + ''
    # Keep Wine's themed controls separate from the copies XP loads.
    for arch in i386 x86_64; do
      dir="$out/lib/wine/$arch-windows"
      cp -p "$dir/comctl32_v6.dll" "$dir/win4wine-controls.dll"
    done
  '';
})
