# 基本信息
这是我的 NixOS 个人配置仓库。

此配置使用 [`KDE Plasma`](https://github.com/kde/plasma-desktop) 桌面环境，并且提供实验性的 [`XP-Shell`](https://github.com/mikuta0407/win4wine) 桌面环境，使用[`Den`](https://github.com/denful/den)维护配置，提供[`disko`](https://github.com/nix-community/disko)配置进行声明式硬盘分区，以及[`preservation`](https://github.com/nix-community/preservation)配置保持系统无状态。软件源主要使用[`unstable`](https://github.com/nixos/nixpkgs/tree/nixos-unstable)分支，也有最新的[`stable`](https://github.com/nixos/nixpkgs/tree/nixos-26.05)分支、[`nixpkgs-unstable`](https://github.com/nixos/nixpkgs/tree/nixpkgs-unstable)分支、以及[`nixos-unstable-small`](https://github.com/NixOS/nixpkgs/tree/nixos-unstable-small)分支可选。

此配置为自用，或许可以面向没有开发工作并且轻度使用电脑的桌面端用户。

| 主机                            | 状态           |
| ------------------------------- | ------------ |
| `nixos06`：包含我正在使用的所有配置 | 正常 (暂未开启`disko`与`preservation`) |
| `mini06`：我的最小化配置（带桌面）  | 实验中 |

`assets`文件夹下包含了[壁纸](https://pixiv.net/artworks/121023003)与自制 NixOS Logo.

关于如何安装，可以参考 [NixOS 安装指南](https://github.com/Waroku06/nixos-config/wiki/NixOS-%E5%AE%89%E8%A3%85%E6%8C%87%E5%8D%97)。

# 桌面快捷键

安装与打包详情见 [XP-Shell 文档](modules/packages/xp/readme.md)。

| 场景 | 快捷键 | 功能 |
| --- | --- | --- |
| 登录界面 | `F1` | 打开会话选择菜单，可选择 Plasma、Windows XP 桌面（Wayland）或 Windows XP 桌面（X11） |
| Plasma、XP-Shell（Wayland / X11） | `Ctrl+Alt+T` | 打开 Kitty |
| Plasma、XP-Shell（Wayland） | `Ctrl+Alt+P` | 打开 Fuzzel 应用启动器 |
| XP-Shell（X11） | `Ctrl+Alt+P` | 打开 Rofi 应用启动器 |
| Plasma、XP-Shell（Wayland / X11） | `Ctrl+Alt+V` | 打开剪贴板历史，选择条目后用 `Ctrl+V` 粘贴 |
| Plasma、XP-Shell（Wayland / X11） | `Print` | 打开 Flameshot 区域截图 |
| Plasma | `Meta+Shift+S` | 打开 Flameshot 区域截图 |

# (自用) 一些手动设置
以下是我懒得写、或者我不会写的配置，以及某些应用的手动配置，需要手动操作：

1. 打开 OBS Studio，设置**原生分辨率**而不是 1080P. 在 设置/输出 先把简单改为**高级**，然后在录制那一栏把编码器改为 **x264**。
2. 配置 Wine：确认自己的代理可用，然后打开终端，输入 winetricks，在里面安装 cjkfonts。

# 参考资料
[Ryan Yin, NixOS & Flakes Book](https://nixos-and-flakes.thiscute.world/zh/)

[Vimjoyer, Ultimate NixOS Desktop: Niri, Noctalia Shell, and the Dendritic Pattern | Full Setup](https://www.youtube.com/watch?v=aNgujRXDTdE)

[Vimjoyer, Explode Root On Every Boot | Simplest Impermanent NixOS Setup 2026 feat. disko](https://www.youtube.com/watch?v=ZKBSWS7OOb4)

[知狐，NixOS 安装 Rime 输入法](https://zhuanlan.zhihu.com/p/1963358188226183647)

[Youthdreamer/nixos-config](https://github.com/Youthdreamer/nixos-config)

[HPCesia/nix-config](https://repo.hpcesia.com/HPCesia/nix-config)

[ryan4yin/nix-config](https://github.com/ryan4yin/nix-config)

[Adda/nixos-config](https://codeberg.org/Adda/nixos-config)

[RafaelMuijsert/nixos-config](https://github.com/RafaelMuijsert/nixos-config)
