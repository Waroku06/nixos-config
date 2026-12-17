# XP-Shell

Win4Wine 在打过补丁的 Wine 中运行 Windows XP 的 `explorer.exe`，用它提供任务栏、开始菜单、桌面和资源管理器。Linux 应用通过 Win4Wine 的窗口桥接使用 XP 窗框和任务栏。软件包固定在 `v0.20.0` 之后的上游主分支提交 `b9f0097`（2026 年 12 月 17 日）。 [上游源码](https://github.com/mikuta0407/win4wine/tree/b9f0097fd74fc2e861b8bb32a64d1254313ecbb1)

本仓库的 `gui` aspect 同时引入 XP-Shell（`den.ful.gui.xp`）和 Plasma。在 `x86_64-linux` 上可以用 `nix build .#win4wine` 单独构建软件包。启用 XP-Shell 后由 LightDM 登录，未保存会话偏好时默认选择 XP-Shell Wayland。 [桌面配置](../../aspects/gui/def.nix) · [XP-Shell 模块](../../aspects/gui/xp.nix) · [软件包导出](default.nix)

| 登录界面选项 | 会话 ID | 窗口管理 |
| --- | --- | --- |
| Windows XP 桌面（Wayland） | `xp-shell-wayland` | labwc 和 wlroots，XP 与其他 X11 程序通过 Xwayland 运行 |
| Windows XP 桌面（X11） | `xp-shell` | Xorg、Win4Wine 自带的 X11 窗口管理器和 Picom（用 `--no-use-damage` 避免还原后只显示标题栏，会增加重绘开销） |

## 初次使用

用登录桌面的普通用户运行 `win4wine setup` 下载简体中文 Windows XP Professional SP3（x86）VL 镜像，或用 `win4wine setup --iso /path/to/xp.iso` 提供本地的 VL 或零售版镜像。安装器校验镜像的 SHA-256，再提取 XP 资源并建立独立的 Wine 前缀。首次登录 XP-Shell 时也可在弹出的终端中完成安装。 [启动与安装脚本](win4wine.sh)

在 XP 欢迎界面按 `F1` 可选择 XP-Shell 或已注册的其他桌面。XP 的登录资源位于 `/var/lib/win4wine/greeter`。管理员可将 `win4wine greeter-assets <已有目录>` 导出的资源部署到该位置，缺少资源时 LightDM 会回退到 GTK 登录界面。 [欢迎界面补丁](zh-cn.patch) · [登录配置](../../aspects/gui/xp.nix)

| 操作 | 用法 |
| --- | --- |
| 启动 Windows 程序 | 从 XP-Shell 中打开的终端运行 `wine './游戏.exe'`，使用会话自己的 Wine 和前缀 |
| 以日文 locale 启动程序 | `win4wine-wine --locale ja_JP.UTF-8 './游戏.exe'`，为这次启动设置 `LANG` 和 `LC_ALL` |
| 调整 XP 的 DPI | 注销 XP-Shell 后运行 `win4wine display --dpi 144`，修改 Wine 前缀中的 XP DPI |
| 打开任务管理器 | `Ctrl+Shift+Esc` 或 `Ctrl+Alt+Delete` |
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

- Wine 11.0、labwc 0.8.3 和 wlroots 0.18.2 采用该 Win4Wine 提交指定的版本。labwc 将 wlroots 和 libsfdo 作为静态子项目构建。Wine、labwc 和 wlroots 各自先应用 Win4Wine 随附的补丁，再用 `git apply` 应用本目录的补丁。构建时检查 Wine 的 XComposite、GStreamer、PulseAudio 和 CUPS 支持。 [Win4Wine 打包](./_package.nix) · [Wine 构建](./_wine.nix) · [labwc 和 wlroots 构建](./_labwc.nix)
- 通过 Nix 构建 Win32 和 Linux 桥接程序。会话管理、应用列表、光标生成和 LightDM 登录使用上游的 C 程序。构建时测试简体中文应用列表、应用变更监视、登录会话选择、DPI 和只读桥接程序的升级。模块还配置锁屏 PAM 服务、Polkit（含 `win4wine-network` 修复网络连接的 `org.win4wine.network` 策略）和简体中文、日文 locale。 [打包入口](./_package.nix) · [NixOS 模块](../../aspects/gui/xp.nix)
- 上游已将安装工具迁移到 Go。本包从 [c7bae37](https://github.com/mikuta0407/win4wine/tree/c7bae378ea886ce664321663095ac3b873abec70) 单独取用介质提取、前缀配置和开始菜单固定项的 Python 脚本，以保留简体中文安装和升级流程。安装器用文件锁串行化资源提取与前缀配置，并在 Xvfb 中初始化 Wine 前缀。软件包更新后，初始化流程会将现有前缀切换到新包使用的 Wine。桥接程序先复制到临时目录，再原子替换前缀里的只读旧文件。 [启动与安装脚本](win4wine.sh)
- 为 X11 和 Wayland 分别设置 GTK、Qt 和 Fcitx 5 的会话环境，通过 `kcminputrc` 给 KDE 应用指定 XP 光标主题。LightDM 启动会话时，在显示就绪后把显示和光标环境传给 D-Bus 与 systemd 用户服务，退出时清理会话环境。 [会话环境](win4wine.sh) · [光标配置](./_package.nix)
- 由 LightDM 启动的 XP Wayland 会话在收到 logind 关机或重启通知时先请求 supervisor 退出，让 labwc 在 logind 仍可响应时释放设备。若 3.5 秒后 labwc 仍在运行，则向它发送 SIGTERM。最多等待 4.5 秒，普通注销时自动解除延时锁。用 `nix build .#win4wine.tests.prepare-shutdown` 在独立 D-Bus 上测试。 [退出脚本](prepare-shutdown.py)
- Wayland 会话将系统的 `/etc/win4wine/wayland.json` 与用户的 `session.json` 合并，系统声明的字段优先。合并结果只写入当前会话的临时目录，保留用户配置。当前桌面模块把内屏 `eDP-1` 的输出缩放设为 `1.5`，启用触屏并禁用触控板。这个输出倍率由 labwc 应用，XP 的 DPI 在 Wine 前缀中独立设置。 [Wayland 配置](../../aspects/gui/xp.nix) · [桌面补丁](nixos-desktop.patch)
- XP-Shell 使用 Flameshot。Wayland 的 Screenshot 和 ScreenCast 接口交给 wlr portal，其余接口默认走 GTK。X11 使用 Flameshot 的原生捕获。Plasma 的 `Print` 和 `Meta+Shift+S` 在 Plasma 模块中绑定到 Flameshot。 [XP-Shell 模块](../../aspects/gui/xp.nix) · [Plasma 模块](../../aspects/gui/plasma.nix) · [桌面快捷键](../../../readme.md#桌面快捷键)

## 对上游的修改

### Win4Wine

| 补丁 | 修改内容 |
| --- | --- |
| [zh-cn.patch](zh-cn.patch) | 支持简体中文 XP 媒体的语言识别、字体和声音提取，配置宋体、控制台字体和中文键盘布局，本地化欢迎界面、开始菜单、Polkit 权限对话框和资源管理器右键菜单，并为欢迎界面保留 `F1` 跨桌面会话选择。 |
| [taskbar.patch](taskbar.patch) | 将 D-Bus 通知关联到托盘图标和任务栏按钮。用发送方 PID、应用标识和窗口标题选择唯一窗口。若候选并列或目标已激活，保留托盘提醒，跳过任务栏闪烁。任务栏还原 Linux 窗口时先播放标题栏动画，再发送 `switch` 让窗口管理器置前。 |
| [nixos-desktop.patch](nixos-desktop.patch) | 适配X11 的 Picom 重绘、资源管理器的 Kitty 和 Kate 入口及「用 Linux 应用打开…」、`C:`/`H:`/`Z:` 回收站 `INFO2`、Wayland 会话配置和退出清理、分数缩放光标、分层窗口透明区、Fcitx 5、媒体快捷键、Pavucontrol、剪贴板历史和 `win4wine-wine --locale`。 [应用选择器](open-with.py) |

### Wine 11.0

| 补丁 | 修改内容 |
| --- | --- |
| [wine-z-recycle.patch](wine-z-recycle.patch) | 当 XP-Shell 将 `Z:` 映射到宿主 `/` 时，把 `Z:\RECYCLER` 重定向至前缀内部，同时保留 `INFO2` 中的 `Z:` 原路径。 |
| [wine-x11-surface-shape.patch](wine-x11-surface-shape.patch) | 加速子窗口在切换全屏时替代 GDI surface，Wine 重新同步父窗口的 X11 区域，避免沿用旧 surface 的裁剪形状。 |
| [wine-x11-child-presentation.patch](wine-x11-child-presentation.patch) | 从 Wine 上游回移 `3394b734`，允许子窗口在独占全屏的顶层窗口中提交 Direct3D 画面。 |
| [wine-xp-animation-fix.patch](wine-xp-animation-fix.patch) | Wine 和 Linux 窗口代理共用 `Win4WineTaskbarRect`，从 XP 任务栏的 `ToolbarWindow32` 查询目标按钮的矩形。普通最大化和从最大化还原时跳过这次跨进程查询。将最小化窗口的还原交给 `WM_SYSCOMMAND SC_RESTORE`，让窗口在动画结束后再激活，避免提前显示。忽略 XWayland 重新映射窗口时短暂报告的 `IconicState`。动画复用正常窗框的主题按钮布局，在位置固定的透明分层窗口内逐帧更新标题栏。 |

### labwc 0.8.3

在仓库根目录运行 `nix build .#win4wine.tests.xwayland-shape --no-link`，可在 Xvfb 中独立测试 labwc。[测试](wayland-compositor-test.patch)在 1.5 倍缩放下检查 Wine 窗口隐藏、改变形状、重新显示后的裁剪区域，同时检查窗口 PID，以及从最大化窗口切换到普通窗口和最小化窗口时的焦点和堆叠顺序。无需启动 XP-Shell 或访问 Wine 前缀。

| 补丁 | 修改内容 |
| --- | --- |
| [labwc-window-pid.patch](labwc-window-pid.patch) | 将 Wayland 客户端进程号或 Xwayland 窗口进程号随应用标识写入 `classes.tsv`。X11 会话由 [taskbar.patch](taskbar.patch) 读取 `_NET_WM_PID`，两个会话使用同一格式。 |
| [labwc-explicit-sync.patch](labwc-explicit-sync.patch) | 在渲染器和 DRM 设备支持时公布 `wp_linux_drm_syncobj_manager_v1`，让 Wayland 客户端协商显式同步。 |
| [labwc-xp-dialog-focus.patch](labwc-xp-dialog-focus.patch) | 将焦点留给 XP 对话框，避免其变暗的背景窗口先映射时抢走焦点。 |
| [labwc-xp-dialog-background.patch](labwc-xp-dialog-background.patch) | 在关机和注销对话框弹出时，由合成器捕获各输出，包含任务栏、Xwayland 和原生 Wayland 窗口。参考 X11 的褪色节奏，确认框弹出约 1.4 秒后，背景在约 4 秒内逐渐变成灰度。确认框保持彩色，关闭后恢复实时桌面。 |
| [labwc-fullscreen.patch](labwc-fullscreen.patch) | 区分 XP 桌面与全屏应用，只在活动的全屏应用完全覆盖任务栏时隐藏任务栏。全屏应用隐藏 XP 窗框，普通窗口的 XP 窗框保留客户区的透明度。DRM 输出由 page flip 调度，去掉额外的帧间隔等待。 |
| [labwc-xwayland-viewport.patch](labwc-xwayland-viewport.patch) | 按 Xwayland 模拟的 RandR 模式配置全屏窗口，按 viewport 的目标尺寸渲染和缩放窗口形状，让请求低分辨率的程序铺满输出。处理延迟到达的 X Shape 回复时，只更新当前 Wayland 表面对应的有效场景节点，避免资源管理器隐藏或重用窗口后访问已释放的表面导致合成器崩溃。 |

### wlroots 0.18.2

| 补丁 | 修改内容 |
| --- | --- |
| [wlroots-shaped-opacity.patch](wlroots-shaped-opacity.patch) | 根据 X11 窗口的形状计算不透明区域，使带透明洞的 XRGB 窗框可以正确合成。 |
| [wlroots-explicit-sync.patch](wlroots-explicit-sync.patch) | 将 wlroots 0.19 的 DRM syncobj 支持回移到 0.18.2，涵盖 GLES2 合成、场景与光标缓冲区、DRM 输出的同步栅栏和多 GPU 路径。 |
| [wlroots-xwayland-randr.patch](wlroots-xwayland-randr.patch) | 读取 Xwayland 的 RandR 模拟模式并通知 labwc，合成时采用 Xwayland 指定的 viewport 目标尺寸。 |
| [wlroots-xwayland-unmap-clear-minimized.patch](wlroots-xwayland-unmap-clear-minimized.patch) | XWayland 窗口从 `WithdrawnState` 重新映射时清除陈旧的 `minimized` 标志，避免 Wine 还原最小化窗口时短暂写入 `IconicState`。 |

Horizon 启动的 Minecraft 已验证可以协商 DRM 显式同步。内屏帧呈现不流畅的原因仍待确认。
