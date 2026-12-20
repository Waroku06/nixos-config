{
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
    homeManager = { pkgs, ... }: {
      home.packages = with pkgs; [
        wineWow64Packages.unstable
        winetricks
        vulkan-loader
        vulkan-validation-layers
        vulkan-tools
        javaPackages.compiler.openjdk25 # java25，运行 Minecraft 用
        prismlauncher
      ];
    };
  };
}
