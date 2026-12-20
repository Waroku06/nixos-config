{ inputs, lib, ... }:
let
  waylandSettings = {
    disable_touchscreen = false;
    disable_touchpad = true;
    outputs."eDP-1".scale = 1.5;
  };
in
{
  den.ful.gui.xp.homeManager.nixpkgs.overlays = [
    (_final: prev: {
      prismlauncher = prev.symlinkJoin {
        name = "prismlauncher-xp-wayland";
        paths = [ prev.prismlauncher ];
        nativeBuildInputs = [ prev.makeWrapper ];
        postBuild = ''
          wrapProgram "$out/bin/prismlauncher" --run '
            if [[ "''${XDG_CURRENT_DESKTOP:-}" == XP-Shell && "''${XDG_SESSION_TYPE:-}" == wayland && -n "''${WAYLAND_DISPLAY:-}" ]]; then
              export SDL_VIDEO_DRIVER="''${SDL_VIDEO_DRIVER:-wayland}"
            fi
          '
        '';
      };
    })
  ];

  den.ful.gui.xp.nixos =
    { pkgs, ... }:
    let
      win4wine = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.win4wine;
    in
    {
      environment.systemPackages = [ win4wine ] ++ win4wine.desktopTools;
      i18n.extraLocales = [
        "zh_CN.UTF-8/UTF-8"
        "ja_JP.UTF-8/UTF-8"
      ];
      services.xserver = {
        enable = true;
        exportConfiguration = true;
        displayManager.lightdm = {
          enable = true;
          greeters.gtk.enable = false;
          greeter = {
            name = "xp-greeter";
            package = pkgs.linkFarm "win4wine-xgreeters" {
              "xp-greeter.desktop" = "${win4wine}/share/xgreeters/xp-greeter.desktop";
            };
          };
          extraSeatDefaults = ''
            user-session=xp-shell-wayland
          '';
        };
      };
      services.displayManager = {
        sessionPackages = [ win4wine ];
        # LightDM 默认进入 XP Wayland。保留用户从欢迎界面选择的会话。
        defaultSession = lib.mkForce null;
      };
      services.displayManager.plasma-login-manager.enable = lib.mkForce false;
      xdg.portal = {
        extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
        wlr = {
          enable = true;
          settings.screencast = {
            chooser_type = "simple";
            chooser_cmd = "${pkgs.slurp}/bin/slurp -f 'Monitor: %o' -or";
          };
        };
        config = {
          xp-shell = {
            default = [ "gtk" ];
            "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
            "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
          };
          xp-shell-x11 = {
            default = [ "gtk" ];
            # Flameshot falls back to its native X11 capture without this portal.
            "org.freedesktop.impl.portal.Screenshot" = [ "none" ];
          };
        };
      };
      security.polkit.enable = true;
      security.pam.services.win4wine-lock.text = ''
        auth include login
        account include login
      '';
      environment.etc."win4wine/wayland.json".text = builtins.toJSON waylandSettings;
      environment.etc."win4wine/greeter.json".text = builtins.toJSON {
        assets = "/var/lib/win4wine/greeter";
        fallback = "${pkgs.lightdm-gtk-greeter}/bin/lightdm-gtk-greeter";
      };
      systemd.tmpfiles.rules = [ "d /var/lib/win4wine 0755 root root -" ];
    };
}
