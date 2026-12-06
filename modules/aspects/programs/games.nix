{ inputs, ... }: {
  flake-file = {
    nixConfig = {
      extra-substituters = [
        "https://prismlauncher.cachix.org"
      ];
      extra-trusted-public-keys = [
        "prismlauncher.cachix.org-1:9/n/FGyABA2jLUVfY+DEp4hKds/rwO+SCOtbOkDzd+c="
      ];
    };
    inputs.prismlauncher = {
      url = "github:PrismLauncher/PrismLauncher"; # Minecraft 启动器
      # Optional: Override the nixpkgs input of prismlauncher to use the same revision as the rest of your flake
      # Note that this may break the reproducibility mentioned above, and you might not be able to access the binary cache
      #
      # inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  den.ful.programs.games = {
    nixos = { pkgs, ... }: {
      # Steam 在 Niri 下黑屏的解决方案
      #       nixpkgs.overlays = [
      #         (final: prev: {
      #           steam = prev.steam.override {
      #             extraArgs = "-cef-disable-gpu-compositing";
      #           };
      #         })
      #       ];
      programs.steam = {
        enable = true;
        extraPackages = [
          pkgs.kdePackages.breeze
        ];
      };
    };
    homeManager =
      { pkgs, ... }:
      let
        system = pkgs.stdenv.hostPlatform.system;
        prism = inputs.prismlauncher.packages.${system}.prismlauncher.override {
          # Minecraft 自带的 SDL 在运行时加载 libxkbcommon。
          additionalLibs = [ inputs.prismlauncher.inputs.nixpkgs.legacyPackages.${system}.libxkbcommon ];
        };
        prismWithXpWayland = pkgs.symlinkJoin {
          name = "prismlauncher-xp-wayland";
          paths = [ prism ];
          nativeBuildInputs = [ pkgs.makeWrapper ];
          postBuild = ''
            wrapProgram "$out/bin/prismlauncher" --run '
              if [[ "''${XDG_CURRENT_DESKTOP:-}" == XP-Shell && "''${XDG_SESSION_TYPE:-}" == wayland && -n "''${WAYLAND_DISPLAY:-}" ]]; then
                export SDL_VIDEO_DRIVER="''${SDL_VIDEO_DRIVER:-wayland}"
              fi
            '
          '';
        };
      in
      {
        home.packages = with pkgs; [
          wineWow64Packages.unstable
          winetricks
          vulkan-loader
          vulkan-validation-layers
          vulkan-tools
          javaPackages.compiler.openjdk25 # java25，运行 Minecraft 用
          prismWithXpWayland
        ];
      };
  };
}
