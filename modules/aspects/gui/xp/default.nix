{ lib, ... }:
let
  waylandSettings = {
    disable_touchscreen = false;
    disable_touchpad = true;
    outputs."eDP-1".scale = 1.5;
  };
in
{
  perSystem =
    { pkgs, system, ... }:
    {
      packages = lib.optionalAttrs (system == "x86_64-linux") {
        win4wine = pkgs.callPackage ./_package.nix { inherit waylandSettings; };
      };
    };

  den.ful.gui.xp.nixos =
    { pkgs, ... }:
    let
      win4wine = pkgs.callPackage ./_package.nix { inherit waylandSettings; };
    in
    {
      environment.systemPackages = [ win4wine ] ++ win4wine.desktopTools;
      i18n.extraLocales = [ "zh_CN.UTF-8/UTF-8" ];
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
      security.pam.services.win4wine-lock.text = ''
        auth include login
        account include login
      '';
      environment.etc."win4wine/greeter.json".text = builtins.toJSON {
        assets = "/var/lib/win4wine/greeter";
        fallback = "${pkgs.lightdm-gtk-greeter}/bin/lightdm-gtk-greeter";
      };
      systemd.tmpfiles.rules = [ "d /var/lib/win4wine 0755 root root -" ];
    };
}
