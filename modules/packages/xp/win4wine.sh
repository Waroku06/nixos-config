#!/usr/bin/env bash
set -euo pipefail

tree=@out@/share/win4wine
bridge=$tree/.local/bridge
wine=@wine@
labwc=@labwc@
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
data_dir=$data_home/win4wine
cache_dir=${XDG_CACHE_HOME:-$HOME/.cache}/win4wine
state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/win4wine
config=${XDG_CONFIG_HOME:-$HOME/.config}/win4wine/session.json
assets=$data_dir/assets
prefix=$data_dir/prefix
stamp=$prefix/.win4wine-installed
initializing=$data_dir/.initializing
iso_name=zh-hans_windows_xp_professional_with_service_pack_3_x86_cd_vl_x14-74070.iso
iso_url=https://download.testip.xyz/windows/$iso_name
iso_hash=39430c2b8dd5c21bbd5af9116573f8c574ae896ce31d47280914ef268f01e33f
retail_hash=c54d6c504a0267617a567c994cecc91c80496c5241503efd67a11909b6e0a98b

usage() {
    cat <<'EOF'
用法：win4wine [setup [--iso 文件]]
      win4wine display --dpi 数值
      win4wine brightness [亮度，如 50%]
      win4wine volume [up|down|mute]
      win4wine terminal [命令 [参数…]]
      win4wine launcher
      win4wine clipboard
      win4wine screenshot
      win4wine greeter-assets 目录
首次运行会下载简体中文 Windows XP Professional SP3（x86）ISO 并安装 XP Shell。
也可以用 --iso 提供本地的简体中文原版镜像。安装后从登录界面选择「Windows XP 桌面（Wayland）」或「Windows XP 桌面（X11）」。
EOF
}

die() {
    printf 'win4wine：%s\n' "$*" >&2
    exit 1
}

installed() {
    [[ -f $prefix/xp-shell.json && -f $config && -f $stamp && $(<"$stamp") == @out@ ]]
}

iso_sha256() {
    local digest
    digest=$(sha256sum < "$1")
    printf '%s\n' "${digest%% *}"
}

stop_wine() {
    WINEPREFIX=$prefix timeout 30 "${wine%/wine}/wineserver" -k || true
    WINEPREFIX=$prefix timeout 30 "${wine%/wine}/wineserver" -w
}

setup_locked() (
    local image=$1 digest scratch='' partial='' fresh=0 missing
    local -a extract_options=()
    trap '[[ -z $partial ]] || rm -f -- "$partial"; [[ -z $scratch ]] || rm -rf -- "$scratch"' EXIT
    if [[ -n $image ]]; then
        [[ -f $image ]] || die "找不到 ISO：$image"
        digest=$(iso_sha256 "$image")
        [[ $digest == "$iso_hash" || $digest == "$retail_hash" ]] ||
            die "ISO 校验失败，请使用简体中文 Windows XP Professional SP3（x86）VL 或零售版原版镜像。"
    fi
    if installed; then
        printf '简体中文 XP Shell 已安装。\n'
        return
    fi

    mkdir -p "$cache_dir" "$state_dir"
    if [[ -f $assets/manifest.json ]]; then
        missing=$(python3 "$tree/extract/extract.py" --missing "$assets")
        read -ra groups <<< "$missing"
        for group in "${groups[@]}"; do
            extract_options+=(--only="$group")
        done
    fi
    if [[ ! -f $assets/manifest.json || ${#extract_options[@]} -gt 0 ]]; then
        if [[ -z $image ]]; then
            image=$cache_dir/$iso_name
            if [[ ! -f $image || $(iso_sha256 "$image") != "$iso_hash" ]]; then
                printf '正在下载简体中文 Windows XP Professional SP3（x86）镜像，约 601 MiB。\n'
                partial=$(mktemp "$cache_dir/$iso_name.XXXXXXXX")
                curl --fail --location --proto '=https' --proto-redir '=https' --retry 2 \
                    --connect-timeout 30 --speed-limit 1024 --speed-time 30 \
                    --progress-bar --output "$partial" "$iso_url" ||
                    die '下载失败。可重试，或用 win4wine setup --iso 文件提供镜像。'
                [[ $(iso_sha256 "$partial") == "$iso_hash" ]] || die '下载的 ISO 校验失败。'
                mv -fT -- "$partial" "$image"
            fi
        fi
        printf '正在提取 XP Shell 文件。\n'
        # 在数据目录所在的文件系统内完成提取，再一次性移到正式位置。
        scratch=$(mktemp -d "$data_dir/extract.XXXXXXXX")
        if [[ -f $assets/manifest.json ]]; then
            cp -a --reflink=auto -- "$assets" "$scratch/assets"
        fi
        TMPDIR=$scratch python3 "$tree/extract/extract.py" "${extract_options[@]}" "$image" "$scratch/assets"
        [[ $(python3 "$tree/extract/media.py" "$scratch/assets") == zh_CN ]] ||
            die '镜像没有简体中文 XP Shell 资源。'
        if [[ -f $assets/manifest.json ]]; then
            mv --exchange --no-copy -T -- "$scratch/assets" "$assets"
        else
            mv -T -- "$scratch/assets" "$assets"
        fi
    fi

    if [[ ! -f $stamp ]]; then
        if [[ -e $prefix ]]; then
            [[ -f $initializing ]] || die "配置目录已存在：$prefix"
            stop_wine
            rm -rf -- "$prefix"
        fi
        touch "$initializing"
        fresh=1
    fi

    printf '正在配置 Wine 和 XP 桌面。日志保存在 %s。\n' "$state_dir/setup.log"
    if ! xvfb-run -a -s '-screen 0 1280x800x24' "$0" _prefix "$fresh" >"$state_dir/setup.log" 2>&1; then
        stop_wine || true
        tail -n 20 "$state_dir/setup.log" >&2
        die "XP Shell 安装失败。完整日志：$state_dir/setup.log"
    fi
    printf '%s\n' @out@ > "$stamp.tmp"
    mv -fT -- "$stamp.tmp" "$stamp"
    rm -f -- "$initializing"
    printf '安装完成。请在登录界面选择 Windows XP 桌面会话。\n'
)

setup_prefix() {
    export WINEPREFIX=$prefix WINE=$wine WINEDEBUG=-all
    unset WINEARCH WINESERVER WINELOADER WINEDLLOVERRIDES WIN4WINE_EXTERNAL_SHELL

    if [[ $1 == 1 ]]; then
        python3 "$tree/prefix/create.py" "$assets" "$prefix" --home "$HOME" --wine "$wine"
        python3 "$tree/prefix/display.py" --theme luna --menu xp
        stop_wine
    else
        # Nix store 文件的时间戳相同。用实际 Wine 路径判断是否需要更新前缀。
        if [[ $(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["wine"])' "$prefix/xp-shell.json") != "$wine" ]]; then
            rm -f "$prefix/.update-timestamp"
        fi
        python3 "$tree/prefix/stage.py" "$prefix" --wine "$wine"
    fi
    python3 "$tree/prefix/extras.py" "$prefix" --wine "$wine"
    install -d -m 0700 "$prefix/drive_c/xp/win4wine-z"
    "$bridge/linux-apps" "$prefix" --wine "$wine"
    python3 "$tree/xp-explorer/scripts/pins.py" "$prefix" --wine "$wine"
    stop_wine
    # Wine 已退出，可以补回旧 XP 回收站索引头。
    python3 "$tree/prefix/recycle_info2.py" "$prefix" "$data_dir"
    "$bridge/cursor-theme" "$assets/resources/user32.dll" "$data_home/icons/win4wine-xp"

    python3 - "$config" "$prefix" "$wine" "$state_dir" <<'PY'
import json
from pathlib import Path
import shutil
import sys

config, prefix, wine, state = sys.argv[1:]
path = Path(config)
path.parent.mkdir(parents=True, exist_ok=True)
settings = json.loads(path.read_text()) if path.is_file() else {}
settings.update(prefix=prefix, wine=wine, locale='zh_CN.UTF-8', shell='xp')
settings.setdefault('state', state)
if shutil.which('fcitx5'):
    settings.setdefault('input_method', 'fcitx5')
temp = path.with_suffix('.tmp')
temp.write_text(json.dumps(settings, ensure_ascii=False, indent=2) + '\n')
temp.replace(path)

marker = Path(prefix) / 'xp-shell.json'
metadata = json.loads(marker.read_text())
metadata['wine'] = wine
temp = marker.with_suffix('.tmp')
temp.write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + '\n')
temp.replace(marker)
PY
}

session_environment() {
    unset WIN4WINE_IPC WIN4WINE_LIGHTDM_SESSION WIN4WINE_WAYLAND_CONFIG SESSION_MANAGER WAYLAND_DISPLAY WAYLAND_SOCKET
    export XDG_CURRENT_DESKTOP=XP-Shell XDG_SESSION_DESKTOP=xp-shell XDG_SESSION_TYPE=$1
    # Chromium 会把 all_proxy 指定的 SOCKS 端口当作 HTTP 代理。
    # Dolphin 通过 systemd 用户服务启动浏览器，必须显式传空值才能覆盖服务管理器里的代理。
    if [[ ${all_proxy:-${ALL_PROXY:-}} == socks5://* && -n ${http_proxy:-} && -n ${https_proxy:-} ]]; then
        export all_proxy= ALL_PROXY=
    fi
    export XCURSOR_THEME=win4wine-xp
    export XCURSOR_PATH="$data_home/icons:${XCURSOR_PATH:-$HOME/.icons:/run/current-system/sw/share/icons}"
    XCURSOR_SIZE=$("$bridge/supervisor" --cursor-size "$prefix")
    export XCURSOR_SIZE
    original_config_dirs=${XDG_CONFIG_DIRS:-/etc/xdg}
    export XDG_CONFIG_DIRS="@cursorConfig@:$original_config_dirs"
    if command -v fcitx5 >/dev/null; then
        export QT_IM_MODULE=fcitx XMODIFIERS=@im=fcitx SDL_IM_MODULE=fcitx
    fi
}

finish_login() {
    local type=$1
    # Make sure the variables still belong to this LightDM login.
    if [[ $(timeout 5 systemctl --user show-environment 2>/dev/null | sed -n 's/^XDG_SESSION_ID=//p') == "$XDG_SESSION_ID" ]]; then
        timeout 5 systemctl --user --no-block stop nixos-fake-graphical-session.target || true
        timeout 5 dbus-update-activation-environment DISPLAY= XAUTHORITY= WAYLAND_DISPLAY= \
            XDG_CURRENT_DESKTOP= XDG_SESSION_DESKTOP= XDG_SESSION_TYPE= XCURSOR_PATH= XCURSOR_THEME= XCURSOR_SIZE= \
            "XDG_CONFIG_DIRS=$original_config_dirs" || true
        timeout 5 systemctl --user unset-environment DISPLAY XAUTHORITY WAYLAND_DISPLAY \
            XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE XCURSOR_PATH XCURSOR_THEME XCURSOR_SIZE XDG_SESSION_ID || true
        timeout 5 systemctl --user set-environment "XDG_CONFIG_DIRS=$original_config_dirs" || true
    fi
    if [[ $type == wayland ]]; then
        "$bridge/supervisor" --wayland-logoff || true
    fi
}

run_login() {
    local type=$1 desktop=$2 status=0
    shift 2
    if [[ -z ${XDG_SESSION_ID:-} || $(< /proc/self/cgroup) != */session-"$XDG_SESSION_ID".scope ||
          $(timeout 5 loginctl show-session "$XDG_SESSION_ID" --property=Desktop --value) != "$desktop" ]]; then
        exec "$@"
    fi
    export WIN4WINE_LIGHTDM_SESSION=1
    # logind owns cleanup when it stops the entire session scope.
    trap 'exit 143' TERM
    "$@" || status=$?
    finish_login "$type"
    return "$status"
}

start_shell() {
    [[ -n ${DISPLAY:-} ]] || die 'XP Shell 需要 Xorg 或 Xwayland。'
    if ! installed; then
        xterm -u8 -fa monospace -T '安装 Windows XP Shell' -e "$BASH" -c '
            "$@" || { read -r -p "安装失败，按 Enter 返回登录界面。" || true; exit 1; }
        ' _ "$0" setup
        installed || die "XP Shell 安装失败。日志：$state_dir/setup.log"
    fi
    # 让 D-Bus 激活的 KDE/GTK 程序拿到当前显示和光标环境。
    exec flock --nonblock --close "$data_dir/setup.lock" "$0" _supervisor
}

start_supervisor() {
    if [[ -n ${WIN4WINE_LIGHTDM_SESSION:-} ]]; then
        WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-} XAUTHORITY=${XAUTHORITY:-} \
            timeout 5 dbus-update-activation-environment --systemd DISPLAY XAUTHORITY XDG_CURRENT_DESKTOP \
                XDG_SESSION_DESKTOP XDG_SESSION_TYPE WAYLAND_DISPLAY XCURSOR_PATH XCURSOR_THEME XCURSOR_SIZE XDG_CONFIG_DIRS || true
        # The desktop file leaves target activation to this session so portals
        # start with the Xorg or Xwayland display that is ready now.
        timeout 5 systemctl --user --no-block start nixos-fake-graphical-session.target || true
    fi
    if [[ -n ${WIN4WINE_IPC:-} ]]; then
        # 首次登录时 setup 在 labwc 启动后才写入 session.json。
        python3 "$tree/session/session_settings.py" "$config" > "$WIN4WINE_IPC/session.json"
        config=$WIN4WINE_IPC/session.json
    fi
    if [[ -n ${WIN4WINE_LIGHTDM_SESSION:-} && -n ${WIN4WINE_IPC:-} && -n ${LABWC_PID:-} ]]; then
        # exec 保持当前 PID，监听程序只在本次 Wayland 登录期间运行。
        python3 "$tree/session/prepare-shutdown.py" "$$" "$LABWC_PID" &
    fi
    exec "$bridge/supervisor" --config "$config"
}

export LANG=zh_CN.UTF-8 LC_ALL=zh_CN.UTF-8 LANGUAGE=zh_CN:zh
action=${1:-setup}
if (( $# )); then shift; fi
case "$action" in
    -h|--help)
        usage
        ;;
    setup)
        [[ $EUID != 0 ]] || die '请用登录桌面的普通用户运行 win4wine。'
        image=
        if (( $# )); then
            [[ $# == 2 && $1 == --iso ]] || { usage >&2; exit 2; }
            image=$2
        fi
        umask 077
        mkdir -p "$data_dir"
        exec flock --close "$data_dir/setup.lock" "$0" _setup "$image"
        ;;
    session)
        session_environment x11
        export XDG_CURRENT_DESKTOP=XP-Shell-X11:XP-Shell
        export GDK_BACKEND=x11 QT_QPA_PLATFORM=xcb NIXOS_OZONE_WL=0
        if command -v fcitx5 >/dev/null; then
            # Kitty 的 X11 后端使用 Fcitx 5 提供的 IBus 接口。
            export GTK_IM_MODULE=fcitx GLFW_IM_MODULE=ibus
        fi
        run_login x11 xp-shell "$0" _x11-session
        ;;
    wayland)
        session_environment wayland
        unset DISPLAY XAUTHORITY GTK_IM_MODULE GLFW_IM_MODULE
        export GDK_BACKEND=wayland,x11 QT_QPA_PLATFORM='wayland;xcb' NIXOS_OZONE_WL=1
        if [[ -r /etc/win4wine/wayland.json ]]; then
            export WIN4WINE_WAYLAND_CONFIG=/etc/win4wine/wayland.json
        fi
        run_login wayland xp-shell-wayland "$tree/wayland/session.sh" "$labwc" --config "$config"
        ;;
    _x11-session|_wayland-session)
        start_shell
        ;;
    _supervisor)
        start_supervisor
        ;;
    display)
        [[ $# == 2 && $1 == --dpi ]] || { usage >&2; exit 2; }
        installed || die '请先在 XP 会话之外运行 win4wine setup。'
        exec {session_lock}>"$data_dir/setup.lock"
        flock --nonblock "$session_lock" || die '请先注销 XP 会话。'
        export WINEPREFIX=$prefix WINE=$wine WINEDEBUG=-all
        trap stop_wine EXIT
        xvfb-run -a python3 "$tree/prefix/display.py" --dpi "$2"
        ;;
    brightness)
        case $# in
            0) exec brightnessctl --class=backlight info ;;
            1) exec brightnessctl --class=backlight set "$1" ;;
            *) usage >&2; exit 2 ;;
        esac
        ;;
    volume)
        [[ $# -le 1 ]] || { usage >&2; exit 2; }
        case ${1:-} in
            '') exec wpctl get-volume @DEFAULT_AUDIO_SINK@ ;;
            up) exec wpctl set-volume --limit 1 @DEFAULT_AUDIO_SINK@ 3%+ ;;
            down) exec wpctl set-volume @DEFAULT_AUDIO_SINK@ 3%- ;;
            mute) exec wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
            *) usage >&2; exit 2 ;;
        esac
        ;;
    terminal)
        if [[ ${XDG_SESSION_TYPE:-} == wayland && -n ${WAYLAND_DISPLAY:-} ]]; then
            # labwc's shortcuts run outside the Wine supervisor's environment.
            # Start Kitty through the same bridge as Explorer to inherit the session's Wine.
            exec win4wine-wine --shell xp 'C:\xp\bin\linux-launch.exe' kitty "$@"
        fi
        exec env -u WINEDEBUG -u FONTCONFIG_FILE -u LC_ALL -u LC_CTYPE kitty "$@"
        ;;
    launcher)
        [[ $# == 0 ]] || { usage >&2; exit 2; }
        if [[ ${XDG_SESSION_TYPE:-} == x11 ]]; then
            exec env -u WINEDEBUG -u FONTCONFIG_FILE -u LC_ALL -u LC_CTYPE rofi -show drun -terminal kitty
        fi
        [[ -n ${WAYLAND_DISPLAY:-} ]] || die '请在 XP 桌面会话中打开应用启动器。'
        exec fuzzel --terminal 'win4wine terminal'
        ;;
    clipboard)
        [[ $# == 0 ]] || { usage >&2; exit 2; }
        if [[ ${XDG_SESSION_TYPE:-} == x11 ]]; then
            exec copyq --session xp-shell toggle
        fi
        [[ -n ${WAYLAND_DISPLAY:-} ]] || die '请在 XP 桌面会话中打开剪贴板历史。'
        selection=$(cliphist list | fuzzel --dmenu --only-match --no-run-if-empty \
            --with-nth=2.. --prompt '剪贴板历史 › ') || exit
        [[ -n $selection ]] || exit 0
        printf '%s\n' "$selection" | cliphist decode | wl-copy
        ;;
    screenshot)
        [[ $# == 0 ]] || { usage >&2; exit 2; }
        exec @flameshot@ gui
        ;;
    greeter-assets)
        [[ $# == 1 && -d $1 ]] || { usage >&2; exit 2; }
        [[ -f $assets/manifest.json ]] || die '请先运行 win4wine setup。'
        for file in "$assets"/system32/{logonui.exe,msgina.dll,winlogon.exe} \
            "$assets"/fonts/* "$assets"/themes/Luna/luna.msstyles "$assets"/pictures/*.bmp; do
            [[ ! -f $file ]] || install -Dm644 -- "$file" "$1/${file#"$assets/"}"
        done
        "$bridge/cursor-theme" "$assets/resources/user32.dll" "$1/icons/win4wine-xp"
        ;;
    _setup)
        setup_locked "$1"
        ;;
    _prefix)
        setup_prefix "$1"
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac
