{ inputs, ... }: {
  # 常用软件
  flake-file.inputs.linuxqq-wayland-fix.url = "github:SHORiN-KiWATA/linuxqq-wayland-fix";

  den.ful.programs.daily-use = {
    nixos =
      { options, ... }:
      {
        imports = [ inputs.linuxqq-wayland-fix.nixosModules.default ];
        programs.linuxqq-wayland-fix = {
          enable = true;
          package = options.programs.linuxqq-wayland-fix.package.default.overrideAttrs (old: {
            postPatch = (old.postPatch or "") + ''
              substituteInPlace linuxqq-wayland-fix.in \
                --replace-fail 'preload=""' '
              if [[ ''${XDG_SESSION_TYPE:-} == x11 || -z ''${WAYLAND_DISPLAY:-} && -z ''${WAYLAND_SOCKET:-} ]]; then
                  exec "$QQ" --ozone-platform=x11 "$@"
              fi

              preload=""'
            '';
          });
        };

        # QQ 的大体积转储曾占满根分区。这些上限由 systemd-coredump 全局执行。
        systemd.coredump.settings.Coredump = {
          ProcessSizeMax = "256M";
          ExternalSizeMax = "256M";
          MaxUse = "512M";
          KeepFree = "2G";
        };
      };
    homeManager =
      { pkgs, ... }:
      {
        home.packages = with pkgs; [
          wechat
          obsidian
          libreoffice
          # WPS 诊断工具的桌面文件没有 /usr/bin/ 前缀。
          (wpsoffice-cn.overrideAttrs (old: {
            installPhase = builtins.replaceStrings
              [ "--replace-fail /usr/bin/" ]
              [ "--replace-quiet /usr/bin/" ]
              old.installPhase;
          }))
          google-chrome
        ];
        programs.yazi = {
          enable = true;
          enableBashIntegration = true;
          enableFishIntegration = true;
          shellWrapperName = "y";
        };
      };
  };
}
