#!/bin/bash
# HoYo Wine 统一启动入口（可搬动相对路径，带独占会话锁与日志轮转）
set -euo pipefail

INSTALL_ROOT="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck disable=SC1091
source "$INSTALL_ROOT/common.sh"

MODE="${1:-Launcher}"
shift || true

case "$MODE" in
  Launcher|Genshin|StarRail|ZZZ|BH3|PetitPlanet|Custom|Tool|InstallLauncher|--check) ;;
  *) fail "未知启动模式：$MODE（支持 Launcher / Genshin / StarRail / ZZZ / BH3 / PetitPlanet / Custom / Tool / InstallLauncher / --check）" ;;
esac

assert_platform
validate_path "$INSTALL_ROOT"

# 跨引擎切换自愈：若某游戏刚从 CrossOver(d3dmetal) 切回 Wine(dxmt) 导致 system32 缺少 DXMT DLL，
# 仅在文件缺失且非只读 --check 时从已校验运行库自动补齐（若文件存在但被篡改，仍交由 verify_installation 拦截）。
if [ "$MODE" != "--check" ] && [ -f "$INSTALL_ROOT/$MARKER_NAME" ] && [ -f "$INSTALL_ROOT/State/enabled-games" ] \
   && [ ! -f "$INSTALL_ROOT/Runtime/external-engine.path" ]; then
  _heal_wine="$(resolve_wine_root "$INSTALL_ROOT/Runtime/runtime" 2>/dev/null || true)"
  if [ -n "$_heal_wine" ] && [ -f "$INSTALL_ROOT/Runtime/CORE-SHA256.txt" ] \
     && (cd "$_heal_wine" && /usr/bin/shasum -a 256 -c "$INSTALL_ROOT/Runtime/CORE-SHA256.txt") >/dev/null 2>&1; then
    _heal_enabled="$(/usr/bin/head -n 1 "$INSTALL_ROOT/State/enabled-games")"
    IFS=',' read -r -a _heal_games <<< "$_heal_enabled"
    for _hg in "${_heal_games[@]}"; do
      _hprof="$INSTALL_ROOT/State/$_hg/profile.env"
      _hsys="$INSTALL_ROOT/State/$_hg/prefix/drive_c/windows/system32"
      [ -d "$_hsys" ] || continue
      _hb=""
      [ -f "$_hprof" ] && _hb="$(/usr/bin/awk -F '=' '/^HOYO_BACKEND=/{gsub(/"/,"",$2); print $2}' "$_hprof" | /usr/bin/tail -n 1)"
      if [ "$_hb" != "d3dmetal" ]; then
        for _hdll in d3d11.dll dxgi.dll d3d10core.dll winemetal.dll nvapi64.dll nvngx.dll; do
          if [ ! -e "$_hsys/$_hdll" ] && [ -f "$_heal_wine/lib/wine/x86_64-windows/$_hdll" ]; then
            cp -f "$_heal_wine/lib/wine/x86_64-windows/$_hdll" "$_hsys/$_hdll"
          fi
        done
      fi
    done
  fi
fi

verify_installation "$INSTALL_ROOT"

if [ "$MODE" = "--check" ]; then
  enabled="$(/usr/bin/head -n 1 "$INSTALL_ROOT/State/enabled-games")"
  ok "配置体检通过：已启用游戏 [${enabled}]；安装路径、相对映射与核心组件均完整"
  exit 0
fi

SKIP_HOSTS_HELPER="${HOYO_SKIP_HOSTS_HELPER:-0}"

# 获取单实例独占锁
LOCK_BIN="$INSTALL_ROOT/Apps/米哈游启动器.app/Contents/MacOS/HoYoCompatLauncher"
if [ "${HOYO_LOCK_HELD:-}" != "1" ] && [ -x "$LOCK_BIN" ]; then
  # 仅当锁定器为原生二进制时调用 --with-lock
  if /usr/bin/file -b "$LOCK_BIN" 2>/dev/null | /usr/bin/grep -q 'Mach-O'; then
    exec "$LOCK_BIN" --with-lock "$INSTALL_ROOT" "$INSTALL_ROOT/run.sh" "$MODE" "$@"
  fi
fi

assert_idle

RUNTIME_ROOT="$INSTALL_ROOT/Runtime"
WINE_ROOT="$(resolve_wine_root "$RUNTIME_ROOT/runtime")" || fail "无法定位开源 Wine 运行库"

# 根据模式确定使用的独立 Prefix
GAME_KEY=""
CUSTOM_ID=""
CUSTOM_EXE=""
CUSTOM_COMPAT="proton"
CUSTOM_TIMEOUT_FIX="0"
CUSTOM_DISABLE_SKINNING="0"
CUSTOM_EXTRA_ARGS=""
TOOL_NAME=""
case "$MODE" in
  Genshin)  GAME_KEY="genshin" ;;
  StarRail) GAME_KEY="starrail" ;;
  ZZZ)      GAME_KEY="zzz" ;;
  BH3)      GAME_KEY="bh3" ;;
  PetitPlanet) GAME_KEY="petitplanet" ;;
  Custom)
    CUSTOM_ID="${1:-}"
    shift || true
    [[ "$CUSTOM_ID" =~ ^[A-Za-z0-9_-]+$ ]] || fail "自定义游戏 ID 无效"
    CUSTOM_REG="$INSTALL_ROOT/State/custom-games.tsv"
    [ -f "$CUSTOM_REG" ] && [ ! -L "$CUSTOM_REG" ] || fail "未找到自定义游戏配置清单"
    CUSTOM_ROW="$(/usr/bin/awk -F '\t' -v id="$CUSTOM_ID" '$1==id {print; exit}' "$CUSTOM_REG")"
    [ -n "$CUSTOM_ROW" ] || fail "未找到自定义游戏：${CUSTOM_ID}"
    CUSTOM_EXE="$(printf '%s' "$CUSTOM_ROW" | /usr/bin/awk -F '\t' '{print $2}')"
    CUSTOM_COMPAT="$(printf '%s' "$CUSTOM_ROW" | /usr/bin/awk -F '\t' '{print $3}')"
    CUSTOM_TIMEOUT_FIX="$(printf '%s' "$CUSTOM_ROW" | /usr/bin/awk -F '\t' '{print $4}')"
    CUSTOM_DISABLE_SKINNING="$(printf '%s' "$CUSTOM_ROW" | /usr/bin/awk -F '\t' '{print $5}')"
    CUSTOM_EXTRA_ARGS="$(printf '%s' "$CUSTOM_ROW" | /usr/bin/awk -F '\t' '{print $6}')"
    [ -f "$CUSTOM_EXE" ] || fail "自定义游戏程序不存在：${CUSTOM_EXE}"
    GAME_KEY="custom-${CUSTOM_ID}"
    # 若该自定义游戏尚无独立容器，从现有游戏容器 APFS 秒级克隆一份
    if [ ! -f "$INSTALL_ROOT/State/$GAME_KEY/prefix/system.reg" ]; then
      base_game="$(/usr/bin/head -n 1 "$INSTALL_ROOT/State/enabled-games" | /usr/bin/cut -d, -f1)"
      mkdir -p "$INSTALL_ROOT/State/$GAME_KEY"
      /bin/cp -c -R "$INSTALL_ROOT/State/$base_game/prefix" "$INSTALL_ROOT/State/$GAME_KEY/prefix" 2>/dev/null \
        || /usr/bin/ditto "$INSTALL_ROOT/State/$base_game/prefix" "$INSTALL_ROOT/State/$GAME_KEY/prefix"
      if [ ! -f "$INSTALL_ROOT/State/$GAME_KEY/profile.env" ]; then
        cp -f "$INSTALL_ROOT/State/$base_game/profile.env" "$INSTALL_ROOT/State/$GAME_KEY/profile.env"
      fi
    fi
    ;;
  Tool)
    TOOL_NAME="${1:-}"
    GAME_KEY="${2:-}"
    shift 2 2>/dev/null || true
    case "$TOOL_NAME" in winecfg|regedit) ;; *) fail "仅支持调用 winecfg 或 regedit" ;; esac
    if [ -z "$GAME_KEY" ] || [ ! -f "$INSTALL_ROOT/State/$GAME_KEY/prefix/system.reg" ]; then
      GAME_KEY="$(/usr/bin/head -n 1 "$INSTALL_ROOT/State/enabled-games" | /usr/bin/cut -d, -f1)"
    fi
    ;;
  Launcher|InstallLauncher)
    # 启动器默认复用第一个已启用游戏的 Prefix（均共享 C:\HoYoPlay 与 C:\HoYoGames）
    GAME_KEY="$(/usr/bin/head -n 1 "$INSTALL_ROOT/State/enabled-games" | /usr/bin/cut -d, -f1)"
    ;;
esac

PREFIX="$INSTALL_ROOT/State/$GAME_KEY/prefix"
PROFILE="$INSTALL_ROOT/State/$GAME_KEY/profile.env"
[ -f "$PREFIX/system.reg" ] || fail "游戏 [$GAME_KEY] 的环境尚未初始化，请先在安装器中启用并安装"

mkdir -p "$INSTALL_ROOT/logs"
SESSION="$(mktemp -d "$INSTALL_ROOT/logs/session-${MODE}-$(date +%Y%m%d-%H%M%S).XXXXXX")"
# 仅保留最近 5 次已完成会话日志
completed=()
for dir in "$INSTALL_ROOT"/logs/session-*; do
  [ -d "$dir" ] && [ ! -L "$dir" ] && [ -f "$dir/completed" ] && completed+=("$dir")
done
if [ "${#completed[@]}" -gt 4 ]; then
  for (( i=0; i<${#completed[@]}-4; i++ )); do
    rm -rf "${completed[$i]}"
  done
fi

# 官方米哈游启动器（CEF 网页应用）始终使用内置开源 MSync Wine + DXMT，避免 CrossOver D3DMetal 下静默退出且保留 IPv4 优先下载
FORCE_BACKEND=""
if [ "$MODE" = "Launcher" ] || [ "$MODE" = "InstallLauncher" ]; then
  FORCE_BACKEND="dxmt"
fi
load_game_environment "$RUNTIME_ROOT" "$PREFIX" "$PROFILE" "$FORCE_BACKEND"

# 按所选模式即时配对或清理前缀 system32 中的 DXMT DLL，实现 Wine <-> CrossOver 零重装秒切
mkdir -p "$PREFIX/drive_c/windows/system32"
if [ "${HOYO_BACKEND:-dxmt}" = "d3dmetal" ] && [ -d "$WINE_ROOT/lib64/apple_gptk/wine" ]; then
  for dll in d3d11.dll dxgi.dll d3d10core.dll winemetal.dll nvapi64.dll nvngx.dll; do
    rm -f "$PREFIX/drive_c/windows/system32/$dll"
  done
elif [ "${HOYO_BACKEND:-dxmt}" = "dxmt" ]; then
  for dll in d3d11.dll dxgi.dll d3d10core.dll winemetal.dll nvapi64.dll nvngx.dll; do
    if [ -f "$WINE_ROOT/lib/wine/x86_64-windows/$dll" ]; then
      /usr/bin/cmp -s "$WINE_ROOT/lib/wine/x86_64-windows/$dll" "$PREFIX/drive_c/windows/system32/$dll" 2>/dev/null \
        || cp -f "$WINE_ROOT/lib/wine/x86_64-windows/$dll" "$PREFIX/drive_c/windows/system32/$dll"
    fi
  done
fi

TARGET_WIN=""
TARGET_DIR=""
EXTRA_ARGS_ARR=()
if [ -n "${HOYO_EXTRA_ARGS:-}" ]; then
  # shellcheck disable=SC2206
  EXTRA_ARGS_ARR=( ${HOYO_EXTRA_ARGS} )
fi

if [ "$MODE" = "Custom" ] && [ -n "${HOYO_GLOBAL_EXTRA_ARGS:-}" ]; then
  # shellcheck disable=SC2206
  EXTRA_ARGS_ARR+=( ${HOYO_GLOBAL_EXTRA_ARGS} )
fi
if [ -n "$CUSTOM_EXTRA_ARGS" ]; then
  # shellcheck disable=SC2206
  EXTRA_ARGS_ARR+=( ${CUSTOM_EXTRA_ARGS} )
fi

if [ "$MODE" = "Tool" ]; then
  TARGET_DIR="$PREFIX/drive_c"
  TARGET_WIN="${TOOL_NAME}.exe"
elif [ "$MODE" = "Custom" ]; then
  TARGET_DIR="$(dirname "$CUSTOM_EXE")"
  if [[ "$CUSTOM_EXE" == "$INSTALL_ROOT/Games/"* ]]; then
    rel="${CUSTOM_EXE#"$INSTALL_ROOT/Games/"}"
    TARGET_WIN="C:\\HoYoGames\\${rel//\//\\}"
  elif [[ "$CUSTOM_EXE" == "$INSTALL_ROOT/Launcher/"* ]]; then
    rel="${CUSTOM_EXE#"$INSTALL_ROOT/Launcher/"}"
    TARGET_WIN="C:\\HoYoPlay\\${rel//\//\\}"
  else
    TARGET_WIN="Z:${CUSTOM_EXE//\//\\}"
  fi
elif [ "$MODE" = "InstallLauncher" ]; then
  installer_file="${1:-}"
  if [ -z "$installer_file" ] && [ -f "$INSTALL_ROOT/Launcher/.pending-installer" ]; then
    pending_name="$(/usr/bin/head -n 1 "$INSTALL_ROOT/Launcher/.pending-installer")"
    installer_file="$INSTALL_ROOT/Launcher/Installers/$pending_name"
  fi
  [ -n "$installer_file" ] && [ -f "$installer_file" ] || fail "未找到官方米哈游启动器安装包 EXE，请在界面中选择后重试"
  info "正在以安全兼容模式启动官方安装程序：$(basename "$installer_file")"
  info "请在官方安装界面中将安装路径设为 C:\\HoYoPlay（或保留默认后手动关联）"
  TARGET_DIR="$(dirname "$installer_file")"
  TARGET_WIN="Z:${installer_file//\//\\}"
elif [ "$MODE" = "Launcher" ]; then
  launcher_exe="$(find_hoyoplay_executable "$INSTALL_ROOT" || true)"
  if [ -n "$launcher_exe" ]; then
    rel="${launcher_exe#"$INSTALL_ROOT/Launcher/"}"
    TARGET_DIR="$(dirname "$launcher_exe")"
    TARGET_WIN="C:\\HoYoPlay\\${rel//\//\\}"
  elif [ -f "$INSTALL_ROOT/Launcher/.pending-installer" ]; then
    pending_name="$(/usr/bin/head -n 1 "$INSTALL_ROOT/Launcher/.pending-installer")"
    installer_file="$INSTALL_ROOT/Launcher/Installers/$pending_name"
    [ -f "$installer_file" ] || fail "尚未安装官方米哈游启动器，请先在安装器中选择官网下载的 HoYoPlay 安装包 EXE"
    info "检测到尚未完成官方启动器安装，正在打开官方安装程序……"
    TARGET_DIR="$(dirname "$installer_file")"
    TARGET_WIN="Z:${installer_file//\//\\}"
  else
    fail "尚未安装官方米哈游启动器（HoYoPlay），请在安装器中选择官方 EXE 安装包或将已有启动器放入 Launcher/ 目录"
  fi
else
  game_exe="$(find_game_executable "$INSTALL_ROOT" "$GAME_KEY" || true)"
  if [ -n "$game_exe" ]; then
    TARGET_DIR="$(dirname "$game_exe")"
    if [[ "$game_exe" == "$INSTALL_ROOT/Games/"* ]]; then
      rel="${game_exe#"$INSTALL_ROOT/Games/"}"
      TARGET_WIN="C:\\HoYoGames\\${rel//\//\\}"
    elif [[ "$game_exe" == "$INSTALL_ROOT/Launcher/"* ]]; then
      rel="${game_exe#"$INSTALL_ROOT/Launcher/"}"
      TARGET_WIN="C:\\HoYoPlay\\${rel//\//\\}"
    else
      TARGET_WIN="Z:${game_exe//\//\\}"
    fi
  else
    warn "未在 Games/$(game_folder_name "$GAME_KEY") 中找到 $(game_display_name "$GAME_KEY") 主程序，尝试打开米哈游官方启动器供下载"
    launcher_exe="$(find_hoyoplay_executable "$INSTALL_ROOT" || true)"
    [ -n "$launcher_exe" ] || fail "未找到 $(game_display_name "$GAME_KEY") 游戏主程序，也未安装官方米哈游启动器。请先在安装器中配置官方启动器并下载游戏到 C:\\HoYoGames\\$(game_folder_name "$GAME_KEY")"
    rel="${launcher_exe#"$INSTALL_ROOT/Launcher/"}"
    TARGET_DIR="$(dirname "$launcher_exe")"
    TARGET_WIN="C:\\HoYoPlay\\${rel//\//\\}"
  fi
fi

# 严格的米哈游专用可执行白名单校验：本兼容层仅限运行原神、崩坏：星穹铁道、绝区零及官方米哈游启动器，禁止调用无关外部程序
assert_allowed_hoyo_target() {
  local win_path="$1" base
  if [ "$MODE" = "Custom" ] && [ -n "$CUSTOM_EXE" ]; then
    return 0
  fi
  if [ "$MODE" = "Tool" ]; then
    case "$TOOL_NAME" in winecfg|regedit) return 0 ;; esac
  fi
  base="$(printf '%s' "$win_path" | /usr/bin/awk -F '\\' '{print tolower($NF)}')"
  case "$base" in
    yuanshen.exe|genshinimpact.exe|starrail.exe|zenlesszonezero.exe|bh3.exe|petitplanet.exe|launcher.exe|hyp.exe)
      return 0
      ;;
    *)
      if [ "$MODE" = "InstallLauncher" ]; then
        case "$base" in
          *zenlesszonezero*setup*.exe|*genshin*setup*.exe|*starrail*setup*.exe|*bh3*setup*.exe|*honkai*setup*.exe|*petitplanet*setup*.exe|*hoyoplay*.exe|*mihoyo*launcher*.exe)
            return 0
            ;;
        esac
      fi
      fail "安全拦截：本兼容层仅限运行米哈游官方游戏与官方启动器，拒绝执行：${base}"
      ;;
  esac
}

assert_allowed_hoyo_target "$TARGET_WIN"

info "运行模式：${MODE}｜图形后端：${HOYO_BACKEND:-dxmt}｜Metal HUD：${HOYO_METAL_HUD:-0}｜日志：${SESSION}/run.log"

CMD_ARGS=("$WINE_BIN" "$TARGET_WIN")
# 仅在启动具体游戏且运行库包含 Valve Proton 开源 Steam 兼容入口时，通过 C:\windows\system32\steam.exe 启动，
# 保持零游戏文件修改、零 DLL 注入。
# 按配置单次批导入 Wine Mac Driver 与 DirectInput 鼠标锁定（替代 7 次串行 reg.exe add，提速约 6 倍）
MACDRV_UPDATED=0
apply_mac_driver_prefs() {
  local want_retina="$1"
  local is_game="${2:-1}"
  local want_clip="n"
  local want_warp="enable"
  if [ "$is_game" = "1" ]; then
    want_clip="y"
    want_warp="force"
  fi
  local want_zfsw="${HOYO_ZFBROWSER_SW:-1}"
  unset ANGLE_DEFAULT_PLATFORM
  if [ "$is_game" = "1" ]; then
    export WINE_CEF_IN_PROCESS_GPU=1
  else
    unset WINE_CEF_IN_PROCESS_GPU
  fi
  local want_state="${want_retina}-g${is_game}-clip${want_clip}-warp${want_warp}-optalt-zfsw${want_zfsw}-v6"
  local stamp="$PREFIX/.macdrv-state"
  if [ ! -f "$stamp" ] || [ "$(/usr/bin/head -n 1 "$stamp" 2>/dev/null || true)" != "$want_state" ]; then
    local reg_tmp="$SESSION/macdrv-prefs.reg"
    cat >"$reg_tmp" <<EOF
Windows Registry Editor Version 5.00

[HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]
"RetinaMode"="${want_retina}"
"CaptureDisplaysForFullscreen"="n"
"EnableAppNap"="n"
"UseConfinementCursorClipping"="${want_clip}"
"CursorClippingLocksWindows"="${want_clip}"
"LeftOptionIsAlt"="y"

[HKEY_CURRENT_USER\\Software\\Wine\\DirectInput]
"MouseWarpOverride"="${want_warp}"

[HKEY_CURRENT_USER\\Software\\Wine\\AppDefaults\\ZFGameBrowser.exe\\DllOverrides]
"libEGL"=-
"libGLESv2"=-
"vulkan-1"=-
EOF
    "$WINE_BIN" reg.exe import "$reg_tmp" >/dev/null 2>&1 || true
    "${WINESERVER_BIN:-$WINE_ROOT/bin/wineserver}" -w >/dev/null 2>&1 || true
    rm -f "$reg_tmp"
    printf '%s\n' "$want_state" > "$stamp"
    MACDRV_UPDATED=1
  fi
}

target_base="$(printf '%s' "$TARGET_WIN" | /usr/bin/awk -F '\\' '{print tolower($NF)}')"
case "$target_base" in
  yuanshen.exe|genshinimpact.exe|zenlesszonezero.exe|bh3.exe|petitplanet.exe)
    if [ "$target_base" = "zenlesszonezero.exe" ]; then
      export WINE_ENABLE_TIMEOUT_FIX=1
    fi
    if [ "${HOYO_RETINA:-1}" = "1" ]; then
      apply_mac_driver_prefs "y" "1"
    else
      apply_mac_driver_prefs "n" "1"
    fi
    PROTON_DIR="$RUNTIME_ROOT/protonextras"
    if [ -f "$PROTON_DIR/steam64.exe" ] && [ -f "$PROTON_DIR/lsteamclient64.dll" ] \
       && [ -f "$PROTON_DIR/steam32.exe" ] && [ -f "$PROTON_DIR/lsteamclient32.dll" ]; then
      mkdir -p "$PREFIX/drive_c/windows/system32" "$PREFIX/drive_c/windows/syswow64"
      /usr/bin/cmp -s "$PROTON_DIR/steam64.exe" "$PREFIX/drive_c/windows/system32/steam.exe" 2>/dev/null \
        || cp -f "$PROTON_DIR/steam64.exe" "$PREFIX/drive_c/windows/system32/steam.exe"
      /usr/bin/cmp -s "$PROTON_DIR/lsteamclient64.dll" "$PREFIX/drive_c/windows/system32/lsteamclient.dll" 2>/dev/null \
        || cp -f "$PROTON_DIR/lsteamclient64.dll" "$PREFIX/drive_c/windows/system32/lsteamclient.dll"
      /usr/bin/cmp -s "$PROTON_DIR/steam32.exe" "$PREFIX/drive_c/windows/syswow64/steam.exe" 2>/dev/null \
        || cp -f "$PROTON_DIR/steam32.exe" "$PREFIX/drive_c/windows/syswow64/steam.exe"
      /usr/bin/cmp -s "$PROTON_DIR/lsteamclient32.dll" "$PREFIX/drive_c/windows/syswow64/lsteamclient.dll" 2>/dev/null \
        || cp -f "$PROTON_DIR/lsteamclient32.dll" "$PREFIX/drive_c/windows/syswow64/lsteamclient.dll"
      # 仅在本次执行过注册表导入时等待 wineserver 落盘，热启动跳过冗余等待
      if [ "$MACDRV_UPDATED" = "1" ]; then
        "${WINESERVER_BIN:-$WINE_ROOT/bin/wineserver}" -w >/dev/null 2>&1 || true
      fi
      CMD_ARGS=("$WINE_BIN" "C:\\windows\\system32\\steam.exe" "$TARGET_WIN")
    fi
    ;;
  starrail.exe)
    if [ "${HOYO_RETINA:-1}" = "1" ]; then
      apply_mac_driver_prefs "y" "1"
    else
      apply_mac_driver_prefs "n" "1"
    fi
    JADEITE_DIR="$RUNTIME_ROOT/jadeite"
    if [ -f "$JADEITE_DIR/jadeite.exe" ] && [ -f "$JADEITE_DIR/game_payload.dll" ] \
       && [ -f "$JADEITE_DIR/launcher_payload.dll" ]; then
      mkdir -p "$PREFIX/drive_c/mgb-jadeite"
      for jf in jadeite.exe game_payload.dll launcher_payload.dll LICENSE.txt; do
        if [ -f "$JADEITE_DIR/$jf" ]; then
          /usr/bin/cmp -s "$JADEITE_DIR/$jf" "$PREFIX/drive_c/mgb-jadeite/$jf" 2>/dev/null \
            || cp -f "$JADEITE_DIR/$jf" "$PREFIX/drive_c/mgb-jadeite/$jf"
        fi
      done
      # 移植自 HoYoBridge：单次批导入星铁 DXMT NVIDIA 扩展注册表项（每个 Prefix 仅初始化一次）
      if [ ! -f "$PREFIX/.jadeite-nv-reg-v1" ]; then
        nv_reg="$SESSION/jadeite-nv.reg"
        cat >"$nv_reg" <<'EOF'
Windows Registry Editor Version 5.00

[HKEY_LOCAL_MACHINE\SOFTWARE\NVIDIA Corporation\Global]
"{41FCC608-8496-4DEF-B43E-7D9BD675A6FF}"=hex:01

[HKEY_LOCAL_MACHINE\SYSTEM\ControlSet001\Services\nvlddmkm]
"{41FCC608-8496-4DEF-B43E-7D9BD675A6FF}"=hex:01

[HKEY_LOCAL_MACHINE\SOFTWARE\NVIDIA Corporation\Global\NGXCore]
"FullPath"="C:\\Windows\\System32"
EOF
        "$WINE_BIN" reg.exe import "$nv_reg" >/dev/null 2>&1 || true
        "${WINESERVER_BIN:-$WINE_ROOT/bin/wineserver}" -w >/dev/null 2>&1 || true
        rm -f "$nv_reg"
        printf '1\n' > "$PREFIX/.jadeite-nv-reg-v1"
      elif [ "$MACDRV_UPDATED" = "1" ]; then
        "${WINESERVER_BIN:-$WINE_ROOT/bin/wineserver}" -w >/dev/null 2>&1 || true
      fi
      if [ "${HOYO_BACKEND:-dxmt}" = "dxmt" ]; then
        export DXMT_ENABLE_NVEXT=1
      fi
      # 移植自 HoYoBridge：国服星铁启动前激活 15 秒 /etc/hosts 兼容窗口（仅首次需一次管理员授权）
      HOSTS_HELPER="$RUNTIME_ROOT/hoyowine-startup-helper"
      HELPER_CLIENT="$LOCK_BIN"
      if [ ! -x "$HELPER_CLIENT" ] && [ -x "$INSTALL_ROOT/Apps/崩坏：星穹铁道.app/Contents/MacOS/HoYoCompatLauncher" ]; then
        HELPER_CLIENT="$INSTALL_ROOT/Apps/崩坏：星穹铁道.app/Contents/MacOS/HoYoCompatLauncher"
      fi
      if [ "${HOYO_REGION:-cn}" = "cn" ] && [ "$SKIP_HOSTS_HELPER" != "1" ] && [ -x "$HOSTS_HELPER" ] && [ -x "$HELPER_CLIENT" ]; then
        if /usr/bin/file -b "$HELPER_CLIENT" 2>/dev/null | /usr/bin/grep -q 'Mach-O'; then
          info "正在建立星铁国服 15 秒 /etc/hosts 启动兼容窗口……"
          "$HELPER_CLIENT" --activate-starrail-hosts "$HOSTS_HELPER" || fail "星铁 /etc/hosts 启动辅助程序激活失败，已中止启动"
        fi
      fi
      CMD_ARGS=("$WINE_BIN" "C:\\mgb-jadeite\\jadeite.exe" "$TARGET_WIN" "--" "-disable-gpu-skinning")
    fi
    ;;
  launcher.exe|hyp.exe)
    # 启动器保持 1x 缩放并放进 1280x730 虚拟桌面，避免 macOS 标题栏盖住启动器顶部按钮
    apply_mac_driver_prefs "n" "0"
    CMD_ARGS=("$WINE_BIN" "explorer.exe" "/desktop=HoYoPlay,1280x730" "$TARGET_WIN" "--in-process-gpu")
    # 启用 IPv4 优先下载时，若 Sophon 残留旧的 IPv6 DNS 缓存则仅清理 host_cache（完整保留下载进度与设置）
    if [ "${WINE_PREFER_IPV4:-1}" = "1" ] && [ -d "$PREFIX/drive_c/users" ]; then
      /usr/bin/python3 - "$PREFIX/drive_c/users" 2>/dev/null <<'PY' || true
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
for pref in root.glob("*/AppData/Roaming/miHoYo/HYP/*/modules/sophon/sophon_net/prefs/local_prefs.json"):
    try:
        data = json.loads(pref.read_text(encoding="utf-8"))
        cache = data.get("net", {}).get("host_cache")
        if not isinstance(cache, list):
            continue
        has_v6 = any(
            ":" in str(ep.get("endpoint_address", ""))
            for item in cache if isinstance(item, dict)
            for ep in item.get("ip_endpoints", []) if isinstance(ep, dict)
        )
        if has_v6:
            data["net"]["host_cache"] = []
            pref.write_text(json.dumps(data, separators=(",", ":")), encoding="utf-8")
    except Exception:
        pass
PY
    fi
    ;;
  *)
    if [ "$MODE" = "Custom" ]; then
      if [ "$CUSTOM_TIMEOUT_FIX" = "1" ]; then
        export WINE_ENABLE_TIMEOUT_FIX=1
      fi
      if [ "${HOYO_RETINA:-1}" = "1" ]; then
        apply_mac_driver_prefs "y" "1"
      else
        apply_mac_driver_prefs "n" "1"
      fi
      case "$CUSTOM_COMPAT" in
        proton|1)
          PROTON_DIR="$RUNTIME_ROOT/protonextras"
          if [ -f "$PROTON_DIR/steam64.exe" ] && [ -f "$PROTON_DIR/lsteamclient64.dll" ] \
             && [ -f "$PROTON_DIR/steam32.exe" ] && [ -f "$PROTON_DIR/lsteamclient32.dll" ]; then
            mkdir -p "$PREFIX/drive_c/windows/system32" "$PREFIX/drive_c/windows/syswow64"
            /usr/bin/cmp -s "$PROTON_DIR/steam64.exe" "$PREFIX/drive_c/windows/system32/steam.exe" 2>/dev/null \
              || cp -f "$PROTON_DIR/steam64.exe" "$PREFIX/drive_c/windows/system32/steam.exe"
            /usr/bin/cmp -s "$PROTON_DIR/lsteamclient64.dll" "$PREFIX/drive_c/windows/system32/lsteamclient.dll" 2>/dev/null \
              || cp -f "$PROTON_DIR/lsteamclient64.dll" "$PREFIX/drive_c/windows/system32/lsteamclient.dll"
            /usr/bin/cmp -s "$PROTON_DIR/steam32.exe" "$PREFIX/drive_c/windows/syswow64/steam.exe" 2>/dev/null \
              || cp -f "$PROTON_DIR/steam32.exe" "$PREFIX/drive_c/windows/syswow64/steam.exe"
            /usr/bin/cmp -s "$PROTON_DIR/lsteamclient32.dll" "$PREFIX/drive_c/windows/syswow64/lsteamclient.dll" 2>/dev/null \
              || cp -f "$PROTON_DIR/lsteamclient32.dll" "$PREFIX/drive_c/windows/syswow64/lsteamclient.dll"
            CMD_ARGS=("$WINE_BIN" "C:\\windows\\system32\\steam.exe" "$TARGET_WIN")
          fi
          ;;
        jadeite)
          JADEITE_DIR="$RUNTIME_ROOT/jadeite"
          if [ -f "$JADEITE_DIR/jadeite.exe" ] && [ -f "$JADEITE_DIR/game_payload.dll" ] \
             && [ -f "$JADEITE_DIR/launcher_payload.dll" ]; then
            mkdir -p "$PREFIX/drive_c/mgb-jadeite"
            for jf in jadeite.exe game_payload.dll launcher_payload.dll LICENSE.txt; do
              if [ -f "$JADEITE_DIR/$jf" ]; then
                /usr/bin/cmp -s "$JADEITE_DIR/$jf" "$PREFIX/drive_c/mgb-jadeite/$jf" 2>/dev/null \
                  || cp -f "$JADEITE_DIR/$jf" "$PREFIX/drive_c/mgb-jadeite/$jf"
              fi
            done
            if [ ! -f "$PREFIX/.jadeite-nv-reg-v1" ]; then
              nv_reg="$SESSION/jadeite-nv.reg"
              cat >"$nv_reg" <<'EOF'
Windows Registry Editor Version 5.00

[HKEY_LOCAL_MACHINE\SOFTWARE\NVIDIA Corporation\Global]
"{41FCC608-8496-4DEF-B43E-7D9BD675A6FF}"=hex:01

[HKEY_LOCAL_MACHINE\SYSTEM\ControlSet001\Services\nvlddmkm]
"{41FCC608-8496-4DEF-B43E-7D9BD675A6FF}"=hex:01

[HKEY_LOCAL_MACHINE\SOFTWARE\NVIDIA Corporation\Global\NGXCore]
"FullPath"="C:\\Windows\\System32"
EOF
              "$WINE_BIN" reg.exe import "$nv_reg" >/dev/null 2>&1 || true
              "${WINESERVER_BIN:-$WINE_ROOT/bin/wineserver}" -w >/dev/null 2>&1 || true
              rm -f "$nv_reg"
              printf '1\n' > "$PREFIX/.jadeite-nv-reg-v1"
            fi
            if [ "${HOYO_BACKEND:-dxmt}" = "dxmt" ]; then
              export DXMT_ENABLE_NVEXT=1
            fi
            CMD_ARGS=("$WINE_BIN" "C:\\mgb-jadeite\\jadeite.exe" "$TARGET_WIN")
            if [ "$CUSTOM_DISABLE_SKINNING" = "1" ]; then
              CMD_ARGS+=("--" "-disable-gpu-skinning")
            fi
          fi
          ;;
      esac
      if [ "$CUSTOM_COMPAT" != "jadeite" ] && [ "$CUSTOM_DISABLE_SKINNING" = "1" ]; then
        CMD_ARGS+=("-disable-gpu-skinning")
      fi
      if [ "$MACDRV_UPDATED" = "1" ]; then
        "${WINESERVER_BIN:-$WINE_ROOT/bin/wineserver}" -w >/dev/null 2>&1 || true
      fi
    fi
    ;;
esac
if [ "${#EXTRA_ARGS_ARR[@]}" -gt 0 ]; then
  CMD_ARGS+=("${EXTRA_ARGS_ARR[@]}")
fi
if [ "$#" -gt 0 ]; then
  CMD_ARGS+=("$@")
fi

status=0
server_status=0
WORK_DIR="$TARGET_DIR"
if [[ "$TARGET_DIR" == "$INSTALL_ROOT/Games"* ]]; then
  rel_dir="${TARGET_DIR#"$INSTALL_ROOT/Games"}"
  [ -d "$PREFIX/drive_c/HoYoGames${rel_dir}" ] && WORK_DIR="$PREFIX/drive_c/HoYoGames${rel_dir}"
elif [[ "$TARGET_DIR" == "$INSTALL_ROOT/Launcher"* ]]; then
  rel_dir="${TARGET_DIR#"$INSTALL_ROOT/Launcher"}"
  [ -d "$PREFIX/drive_c/HoYoPlay${rel_dir}" ] && WORK_DIR="$PREFIX/drive_c/HoYoPlay${rel_dir}"
fi
cd "$WORK_DIR"
"${CMD_ARGS[@]}" >"$SESSION/run.log" 2>&1 || status=$?
"${WINESERVER_BIN:-$WINE_ROOT/bin/wineserver}" -w >>"$SESSION/run.log" 2>&1 || server_status=$?

cat >"$SESSION/result.json" <<EOF
{
  "mode": "${MODE}",
  "game": "${GAME_KEY}",
  "backend": "${HOYO_BACKEND:-dxmt}",
  "app_exit": ${status},
  "server_exit": ${server_status}
}
EOF
printf '%s\n' "$status" >"$SESSION/completed"
exit "$status"
