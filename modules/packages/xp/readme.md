# XP-Shell

Win4Wine 在打过补丁的 Wine 中运行 Windows XP 的 `explorer.exe`，用它提供任务栏、开始菜单、桌面和资源管理器。Linux 应用通过 Win4Wine 的窗口桥接使用 XP 窗框和任务栏。软件包固定在 `v0.17.0` 之后的上游主分支提交 `8fd73d1`（2026 年 12 月 8 日）。 [上游源码](https://github.com/mikuta0407/win4wine/tree/8fd73d15233e63d6c24a3d8a8600b1641f65c6c4)

本仓库的 `gui` aspect 同时引入 XP-Shell（`den.ful.gui.xp`）和 Plasma。在 `x86_64-linux` 上可以用 `nix build .#win4wine` 单独构建软件包。启用 XP-Shell 后由 LightDM 登录，未保存会话偏好时默认选择 XP-Shell Wayland。 [桌面配置](../../aspects/gui/def.nix) · [XP-Shell 模块](../../aspects/gui/xp.nix) · [软件包导出](default.nix)

| 登录界面选项 | 会话 ID | 窗口管理 |
| --- | --- | --- |
| Windows XP 桌面（Wayland） | `xp-shell-wayland` | labwc 和 wlroots，XP 与其他 X11 程序通过 Xwayland 运行 |
| Windows XP 桌面（X11） | `xp-shell` | Xorg、Win4Wine 自带的 X11 窗口管理器和 Picom |

## 初次使用

用登录桌面的普通用户运行 `win4wine setup` 下载简体中文 Windows XP Professional SP3（x86）VL 镜像，或用 `win4wine setup --iso /path/to/xp.iso` 提供本地的 VL 或零售版镜像。安装器校验镜像的 SHA-256，再提取 XP 资源并建立独立的 Wine 前缀。首次登录 XP-Shell 时也可在弹出的终端中完成安装。 [启动与安装脚本](win4wine.sh)

在 XP 欢迎界面按 `F1` 可选择 XP-Shell 或已注册的其他桌面。XP 的登录资源位于 `/var/lib/win4wine/greeter`。管理员可将 `win4wine greeter-assets <已有目录>` 导出的资源部署到该位置，缺少资源时 LightDM 会回退到 GTK 登录界面。 [欢迎界面补丁](zh-cn.patch) · [登录配置](../../aspects/gui/xp.nix)

| 操作 | 用法 |
| --- | --- |
| 启动 Windows 程序 | 从 XP-Shell 中打开的终端运行 `wine './游戏.exe'`，使用会话自己的 Wine 和前缀 |
| 以日文 locale 启动程序 | `win4wine-wine --locale ja_JP.UTF-8 './游戏.exe'`，为这次启动设置 `LANG` 和 `LC_ALL` |
| 调整 XP 的 DPI | 注销 XP-Shell 后运行 `win4wine display --dpi 144`，修改 Wine 前缀中的 XP DPI |
| 打开 Kitty | `Ctrl+Alt+T` |
| 搜索并启动应用 | `Ctrl+Alt+P`，Wayland 使用 Fuzzel，X11 使用 Rofi 的应用模式 |
| 选取剪贴板历史 | `Ctrl+Alt+V` 打开历史，选中条目后用 `Ctrl+V` 粘贴 |
| 区域截图 | 按 `Print` 打开 Flameshot，也可运行 `win4wine screenshot` |

默认用户路径如下，可通过对应的 XDG 目录环境变量调整。 [启动与安装脚本](win4wine.sh)

| 内容 | 路径 |
| --- | --- |
| 会话配置 | `~/.config/win4wine/session.json` |
| XP 资源 | `~/.local/share/win4wine/assets` |
| Wine 前缀 | `~/.local/share/win4wine/prefix` |
| 下载的镜像 | `~/.cache/win4wine/` |
| 安装日志和会话日志 | `~/.local/state/win4wine/`，安装日志名为 `setup.log` |

## NixOS 集成

- Wine 11.0、labwc 0.8.3 和 wlroots 0.18.2 采用该 Win4Wine 提交指定的版本。labwc 将 wlroots 和 libsfdo 作为静态子项目构建。Wine、labwc 和 wlroots 各自先应用 Win4Wine 随附的补丁，再应用本目录的补丁。 [Win4Wine 打包](./_package.nix) · [Wine 构建](./_wine.nix) · [labwc 和 wlroots 构建](./_labwc.nix)
- 通过 Nix 构建 Win32 和 Linux 桥接程序，使用 Nix store 中的依赖、会话启动器和 LightDM 登录程序。模块还配置锁屏 PAM 服务和简体中文、日文 locale。控制面板用 32 位转发程序调用 Windows 目录里的 `rundll32.exe`，使其加载该目录中的 XP Common Controls 6。 [打包入口](./_package.nix) · [rundll32 转发程序](rundll32.c) · [NixOS 模块](../../aspects/gui/xp.nix)
- 安装器用文件锁串行化资源提取与前缀配置，并在 Xvfb 中初始化 Wine 前缀。软件包更新后，初始化流程会将现有前缀更新到新包使用的 Wine 和桥接程序。 [启动与安装脚本](win4wine.sh)
- 为 X11 和 Wayland 分别设置 GTK、Qt 和 Fcitx 5 的会话环境，通过 `kcminputrc` 给 KDE 应用指定 XP 光标主题。LightDM 启动会话时，在显示就绪后把显示和光标环境传给 D-Bus 与 systemd 用户服务，退出时清理会话环境。 [会话环境](win4wine.sh) · [光标配置](./_package.nix)
- Wayland 会话将系统的 `/etc/win4wine/wayland.json` 与用户的 `session.json` 合并，系统声明的字段优先。当前桌面模块把内屏 `eDP-1` 的输出缩放设为 `1.5`，启用触屏并禁用触控板。这个输出倍率由 labwc 应用，XP 的 DPI 在 Wine 前缀中独立设置。 [Wayland 配置](../../aspects/gui/xp.nix) · [会话配置合并](desktop-integration.patch)
- XP-Shell 使用 Flameshot。Wayland 的 Screenshot 和 ScreenCast 接口交给 wlr portal，其余接口默认走 GTK。X11 使用 Flameshot 的原生捕获。Plasma 的 `Print` 和 `Meta+Shift+S` 在 Plasma 模块中绑定到 Flameshot。 [XP-Shell 模块](../../aspects/gui/xp.nix) · [Plasma 模块](../../aspects/gui/plasma.nix) · [桌面快捷键](../../../readme.md#桌面快捷键)

## 对上游的修改

### Win4Wine

| 补丁 | 修改内容 |
| --- | --- |
| [zh-cn.patch](zh-cn.patch) | 支持简体中文 XP 媒体的语言识别、字体和声音提取，配置宋体、控制台字体和中文键盘布局，本地化欢迎界面和开始菜单，并为欢迎界面添加 `F1` 会话选择。 |
| [session-fixes.patch](session-fixes.patch) | 资源管理器可以在 Kitty 中打开当前目录，用 Kate 打开 `.log` 和 `.nix` 文件。为 X11 的 Fcitx 5 候选窗口配置独立主题，修复 `C:` 和 `H:` 的旧 XP 回收站 `INFO2` 索引头。 |
| [desktop-integration.patch](desktop-integration.patch) | 给资源管理器添加「用 Linux 应用打开…」，在 GTK 选择器中优先列出匹配文件类型的 Linux 应用。补充 `Z:` 回收站索引修复、Wayland 会话退出清理和 Nix 声明式显示与输入设置。 [应用选择器](open-with.py) |
| [desktop-apps.patch](desktop-apps.patch) | Wayland 和 X11 注册打开 Kitty 与应用启动器的快捷键。X11 启动 Picom，并注册音量、亮度、截图和剪贴板快捷键。Wayland 为 Linux 窗口的 XP 窗框使用分层窗口，保留应用自身的透明区域。 |
| [wayland-desktop.patch](wayland-desktop.patch) | 为分数缩放生成多尺寸 XP 光标，通过 Xresources 和 XSettings 向 X11 应用发布主题与大小。修复「无线网络连接」窗口的 DPI，以及单击托盘喇叭弹出 XP 音量滑块的行为。混音器和详细音频设置使用 Pavucontrol，媒体音量键通过 `wpctl` 控制默认输出。Wayland 用 `wl-clipboard`、`cliphist` 和 Fuzzel 管理剪贴板历史，X11 用 CopyQ。为 `win4wine-wine` 添加 `--locale`，从开始菜单启动 Linux 应用或从资源管理器打开 Kitty 时清除会覆盖 `LANG` 的变量。 |

### Wine 11.0

| 补丁 | 修改内容 |
| --- | --- |
| [wine-z-recycle.patch](wine-z-recycle.patch) | 当 XP-Shell 将 `Z:` 映射到宿主 `/` 时，把 `Z:\RECYCLER` 重定向至前缀内部，同时保留 `INFO2` 中的 `Z:` 原路径。 |
| [wine-x11-surface-shape.patch](wine-x11-surface-shape.patch) | 加速子窗口在切换全屏时替代 GDI surface，Wine 重新同步父窗口的 X11 区域，避免沿用旧 surface 的裁剪形状。 |
| [wine-x11-child-presentation.patch](wine-x11-child-presentation.patch) | 从 Wine 上游回移 `3394b734`，允许子窗口在独占全屏的顶层窗口中提交 Direct3D 画面。 |

### labwc 0.8.3

| 补丁 | 修改内容 |
| --- | --- |
| [labwc-explicit-sync.patch](labwc-explicit-sync.patch) | 在渲染器和 DRM 设备支持时公布 `wp_linux_drm_syncobj_manager_v1`，让 Wayland 客户端协商显式同步。 |
| [labwc-xp-dialog-focus.patch](labwc-xp-dialog-focus.patch) | 将焦点留给 XP 对话框，避免其变暗的背景窗口先映射时抢走焦点。 |
| [labwc-xp-dialog-background.patch](labwc-xp-dialog-background.patch) | 在关机和注销对话框弹出时，由合成器捕获各输出，包含任务栏、Xwayland 和原生 Wayland 窗口。参考 X11 的褪色节奏，确认框弹出约 1.4 秒后，背景在约 4 秒内逐渐变成灰度。确认框保持彩色，关闭后恢复实时桌面。 |
| [labwc-fullscreen.patch](labwc-fullscreen.patch) | 区分 XP 桌面与全屏应用，只在活动的全屏应用完全覆盖任务栏时隐藏任务栏。全屏应用隐藏 XP 窗框，普通窗口的 XP 窗框保留客户区的透明度。DRM 输出由 page flip 调度，去掉额外的帧间隔等待。 |
| [labwc-xwayland-viewport.patch](labwc-xwayland-viewport.patch) | 按 Xwayland 模拟的 RandR 模式配置全屏窗口，按 viewport 的目标尺寸渲染和缩放窗口形状，让请求低分辨率的程序铺满输出。 |

### wlroots 0.18.2

| 补丁 | 修改内容 |
| --- | --- |
| [wlroots-shaped-opacity.patch](wlroots-shaped-opacity.patch) | 根据 X11 窗口的形状计算不透明区域，使带透明洞的 XRGB 窗框可以正确合成。 |
| [wlroots-explicit-sync.patch](wlroots-explicit-sync.patch) | 将 wlroots 0.19 的 DRM syncobj 支持回移到 0.18.2，涵盖 GLES2 合成、场景与光标缓冲区、DRM 输出的同步栅栏和多 GPU 路径。 |
| [wlroots-xwayland-randr.patch](wlroots-xwayland-randr.patch) | 读取 Xwayland 的 RandR 模拟模式并通知 labwc，合成时采用 Xwayland 指定的 viewport 目标尺寸。 |

Horizon 启动的 Minecraft 已验证可以协商 DRM 显式同步。内屏帧呈现不流畅的原因仍待确认。
