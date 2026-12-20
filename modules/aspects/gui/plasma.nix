{ inputs, ... }:
let
  wallpaper = "${../../../assets/wallpaper/121023003.jpg}";
  desktopId = "562bedb0-2321-4b97-bcd7-0b5763abdb12";
  outputId = "855463bd-b5a0-4569-8488-b1da5f78770b";
  scale = 1.45;
in
{
  flake-file.inputs.plasma-manager = {
    url = "github:nix-community/plasma-manager";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.home-manager.follows = "home-manager";
  };

  den.ful.gui.plasma = {
    nixos.services.desktopManager.plasma6.enable = true;
    nixos.environment.sessionVariables.NIXOS_OZONE_WL = "1";

    homeManager =
      { config, pkgs, ... }:
      let
        profileBin = "${config.home.profileDirectory}/bin";
        fuzzelClipboard = pkgs.writeShellScript "fuzzel-clipboard" ''
          set -eo pipefail
          selection=$(${pkgs.cliphist}/bin/cliphist list |
            ${pkgs.fuzzel}/bin/fuzzel --layer=top --dpi-aware=no --dmenu --only-match --no-run-if-empty \
              --with-nth=2.. --prompt '剪贴板历史 › ') || exit 0
          [[ -n $selection ]] || exit 0
          printf '%s\n' "$selection" | ${pkgs.cliphist}/bin/cliphist decode | ${pkgs.wl-clipboard}/bin/wl-copy
        '';
      in
      {
        imports = [ inputs.plasma-manager.homeModules.plasma-manager ];

        home.packages = [ pkgs.fuzzel ];
        xdg.desktopEntries.fuzzel = {
          name = "Fuzzel";
          genericName = "应用启动器";
          # 按 KWin 的输出缩放设置字号，虚拟输出可能没有有效的物理尺寸。
          exec = "${pkgs.fuzzel}/bin/fuzzel --dpi-aware=no --terminal ${pkgs.kitty}/bin/kitty";
          icon = "system-search";
          categories = [ "Utility" ];
          settings.OnlyShowIn = "KDE;";
        };

        services.cliphist = {
          enable = true;
          allowImages = true;
        };
        xdg.desktopEntries.fuzzel-clipboard = {
          name = "Fuzzel 剪贴板历史";
          exec = "${fuzzelClipboard}";
          icon = "edit-paste";
          settings.OnlyShowIn = "KDE;";
        };

        xdg.dataFile."kglobalaccel/org.flameshot.Flameshot.desktop".source =
          "${pkgs.flameshot}/share/applications/org.flameshot.Flameshot.desktop";

        programs.plasma = {
          enable = true;

          shortcuts = {
            "services/kitty.desktop"._launch = "Ctrl+Alt+T";
            "services/org.kde.konsole.desktop"._launch = [ ];
            "services/fuzzel.desktop"._launch = "Ctrl+Alt+P";
            "services/fuzzel-clipboard.desktop"._launch = "Ctrl+Alt+V";
            # 释放 QQ 通过全局快捷键 portal 注册的 Ctrl+Alt+P。
            linuxqq-wayland-fix."510364A0B53559D18B4364E3C0201275-Ctrl+Alt+P" = [ ];
            "services/org.flameshot.Flameshot.desktop".Capture = [
              "Print"
              "Meta+Shift+S"
            ];
            "services/org.kde.spectacle.desktop" = {
              _launch = [ ];
              FullScreenScreenShot = [ ];
              CurrentMonitorScreenShot = [ ];
              ActiveWindowScreenShot = [ ];
              RectangularRegionScreenShot = [ ];
              WindowUnderCursorScreenShot = [ ];
            };
            kwin = {
              Expose = "Ctrl+F9";
              ExposeAll = [
                "Launch (C)"
                "Ctrl+F10"
              ];
              ExposeClass = "Ctrl+F7";
              "Switch to Desktop 1" = "Ctrl+F1";
              "Switch to Desktop 2" = "Ctrl+F2";
              "Switch to Desktop 3" = "Ctrl+F3";
              "Switch to Desktop 4" = "Ctrl+F4";
            };
            plasmashell = {
              clipboard_action = "Meta+Ctrl+X";
              "next activity" = "Meta+A";
              "previous activity" = "Meta+Shift+A";
            };
          };

          workspace = {
            inherit wallpaper;
            lookAndFeel = "org.kde.breeze.desktop";
            cursor.theme = "Breeze_Light";
            clickItemTo = "open";
          };
          kscreenlocker.appearance = { inherit wallpaper; };

          input.keyboard.layouts = [ { layout = "us"; } ];

          kwin.effects = {
            fallApart.enable = true;
            translucency.enable = true;
            wobblyWindows.enable = true;
          };

          configFile = {
            plasma-localerc.Formats.LANG = "zh_CN.UTF-8";
            kcminputrc."Libinput/1739/52990/SYNA2BA6:00 06CB:CEFE Touchpad".Enabled = false;

            kdeglobals = {
              General = {
                TerminalApplication = "kitty";
                TerminalService = "kitty.desktop";
                UseSystemBell = true;
              };
              KScreen.ScaleFactor = scale;
              "KFileDialog Settings" = {
                "Automatically select filename extension" = true;
                "Breadcrumb Navigation" = true;
                "Show Full Path" = false;
                "Show Preview" = false;
                "Show Speedbar" = true;
                "Show hidden files" = false;
                "Sort directories first" = true;
                "View Style" = "DetailTree";
              };
            };

            dolphinrc = {
              General.LockPanels = false;
              InformationPanel.showHovered = false;
              "KFileDialog Settings" = {
                "Places Icons Auto-resize" = false;
                "Places Icons Static Size" = 22;
              };
            };

            katerc = {
              "KTextEditor Renderer"."Text Font" = "Monospace,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1";
              "KTextEditor View" = {
                "Dynamic Word Wrap" = true;
                "Line Numbers" = true;
              };
              lspclient = {
                AllowedServerCommandLines = "${profileBin}/marksman server,${profileBin}/nil";
                AutoImport = true;
                InlayHints = false;
              };
            };

            klipperrc.General = {
              IgnoreImages = false;
              MaxClipItems = 1000;
              SaveImages = true;
            };

            kwinrc = {
              # KWin 按虚拟桌面和输出的 ID 读取平铺布局。
              Desktops = {
                Id_1 = desktopId;
                Name_1 = "日常";
                Number = 1;
                Rows = 1;
              };
              "Tiling/${desktopId}/${outputId}" = {
                padding = 4;
                tiles = {
                  escapeValue = false;
                  value = builtins.toJSON {
                    layoutDirection = "horizontal";
                    tiles = [
                      { width = 0.25; }
                      { width = 0.5; }
                      { width = 0.25; }
                    ];
                  };
                };
              };

              Wayland = {
                InputMethod = {
                  value = "/run/current-system/sw/share/applications/fcitx5-wayland-launcher.desktop";
                  shellExpand = true;
                };
                # 清理旧声明及重复导出产生的字面量键。
                "InputMethod[$e]".value = null;
                "InputMethod\\x5b$e\\x5d".value = null;
                VirtualKeyboardEnabled = true;
              };
              Xwayland.Scale = scale;
            };
          };
        };
      };
  };
}
