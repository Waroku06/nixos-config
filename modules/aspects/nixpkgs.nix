{
  inputs,
  ...
}:
let
  pc =
    { t, s }:
    import t {
      system = s;
      config.allowUnfree = true;
    };
  mkpk = s: {
    pkgs-stable = pc {
      t = inputs.nixpkgs-stable;
      inherit s;
    };
    pkgs-pkun = pc {
      t = inputs.nixpkgs-pkun;
      inherit s;
    };
    pkgs-small = pc {
      t = inputs.nixpkgs-small;
      inherit s;
    };
  };
in
{
  flake-file.inputs = {
    # 共用主 nixpkgs，保留 Rikka 的上游版本。
    antigravity.inputs.nixpkgs.follows = "nixpkgs";
    codex-cli-nix.inputs.nixpkgs.follows = "nixpkgs";
    linuxqq-wayland-fix.inputs.nixpkgs.follows = "nixpkgs";
    llm-agents.inputs.nixpkgs.follows = "nixpkgs";
    nix-alien.inputs.nixpkgs.follows = "nixpkgs";
    nix-claude-code.inputs.nixpkgs.follows = "nixpkgs";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";
    xiongchenyu6.inputs.nixpkgs.follows = "nixpkgs";
    xp3-brute.inputs.nixpkgs.follows = "nixpkgs";

    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-pkun.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixpkgs-small.url = "github:nixos/nixpkgs/nixos-unstable-small";
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  den.aspects.nixpkgs.nixos = { host, ... }: {
    nix.settings = {
      substituters = [
        "https://mirror.sjtu.edu.cn/nix-channels/store?priority=10"
        "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store?priority=20"
        "https://mirrors.ustc.edu.cn/nix-channels/store?priority=30"
        "https://ryoppippi.cachix.org"
      ];
      trusted-public-keys = [
        "ryoppippi.cachix.org-1:b2LbtWNvJeL/qb1B6TYOMK+apaCps4SCbzlPRfSQIms="
      ];
      auto-optimise-store = true;
    };
    nixpkgs.overlays = [
      inputs.nur.overlays.default
    ];
    nixpkgs.config.allowUnfree = true;
    _module.args = mkpk host.system;
  };
  den.aspects.nixpkgs.homeManager = { pkgs, ... }: {
    nixpkgs.overlays = [
      inputs.nur.overlays.default
    ];
    nixpkgs.config.allowUnfree = true;
    _module.args = mkpk pkgs.stdenv.hostPlatform.system;
  };
  perSystem =
    { system, ... }:
    {
      _module.args = mkpk system;
    };
}
