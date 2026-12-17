{ inputs, ... }: {
  flake-file = {
    inputs = {
      codex-cli-nix = {
        url = "github:sadjow/codex-cli-nix";
      };
      codex-desktop-linux = {
        url = "github:ilysenko/codex-desktop-linux";
        inputs.nixpkgs.follows = "nixpkgs";
      };
      llm-agents.url = "github:numtide/llm-agents.nix";
      xiongchenyu6.url = "github:xiongchenyu6/nur-packages";
      nix-claude-code.url = "github:ryoppippi/nix-claude-code";
    };
    nixConfig = {
      extra-substituters = [ "https://ryoppippi.cachix.org" ];
      extra-trusted-public-keys = [
        "ryoppippi.cachix.org-1:b2LbtWNvJeL/qb1B6TYOMK+apaCps4SCbzlPRfSQIms="
      ];
    };
  };
  den.ful.programs.ai.homeManager = { config, lib, osConfig, pkgs, ... }: {
    imports = [ inputs.codex-desktop-linux.homeManagerModules.default ];
    programs.codexDesktopLinux = {
      enable = true;
      computerUseUi.enable = true;
      linuxFeatures = [ "ui-tweaks" "browser-proxy" ];
      package = (inputs.codex-desktop-linux.packages.${pkgs.stdenv.hostPlatform.system}.codex-desktop.override {
        enableComputerUseUi = config.programs.codexDesktopLinux.computerUseUi.enable;
        linuxFeatureIds = config.programs.codexDesktopLinux.linuxFeatures;
      }).overrideAttrs (old: {
        src = pkgs.applyPatches {
          inherit (old) src;
          patches = [ ../../packages/codex/linux-cua.patch ];
        };
        # XP-Shell uses wlroots on Wayland and also offers a native X11 session.
        postInstall = (old.postInstall or "") + ''
          wrapProgram "$out/bin/codex-desktop" \
            --prefix PATH : "${pkgs.lib.makeBinPath [ pkgs.grim pkgs.wtype pkgs.xdotool pkgs.wmctrl pkgs.xprop ]}"
        '';
      });
    };
    # Electron loads feature availability before it starts the browser helper.
    xdg.configFile."codex-desktop/electron-flags.conf" =
      let proxy = osConfig.networking.proxy;
      in lib.mkIf (proxy.httpsProxy != null) {
        text = ''
          --proxy-server=${proxy.httpsProxy}
          --proxy-bypass-list=${lib.replaceStrings [ "," "::1" ] [ ";" "[::1]" ] proxy.noProxy}
        '';
      };
    dconf.settings."org/gnome/desktop/interface".toolkit-accessibility = true;
    nixpkgs.overlays = [ inputs.nix-claude-code.overlays.default ];
    home.packages = [
      inputs.xiongchenyu6.packages.${pkgs.stdenv.hostPlatform.system}.cc-switch
      inputs.codex-cli-nix.packages.${pkgs.stdenv.hostPlatform.system}.default
      pkgs.claude-code
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.gemini-cli
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode2
    ];
  };
}
