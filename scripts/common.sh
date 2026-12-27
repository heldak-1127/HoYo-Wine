#!/bin/bash
# HoYo Wine 公共函数库（安装器、启动入口、清理与诊断共用）

MARKER_NAME=".hoyo-compat-v1"
DEFAULT_WINE_VERSION="crossover-11.0-1"
DEFAULT_WINE_URL="https://github.com/yaagl/anime-game-wine/releases/download/wine-crossover-11.0-1-signed/wine-crossover-11.0-1-osx64-signed.tar.xz"
DEFAULT_WINE_SHA256="89fa7e90fb626523a90d5867a03c6be785d017176739c6320a3b86c7838c3a35"

DEFAULT_DXMT_VERSION="v0.81"
DEFAULT_DXMT_URL="https://github.com/3Shain/dxmt/releases/download/v0.81/dxmt-v0.81.tar.gz"
DEFAULT_DXMT_SHA256="476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3"
CROSSOVER_DEFAULT_ROOT="/Applications/CrossOver.app/Contents/SharedSupport/CrossOver"

fail() {
  echo "✗ $*" >&2
  exit 1
}

info() {
  echo "▸ $*"
}

ok() {
  echo "✓ $*"
}

warn() {
  echo "⚠ $*" >&2
}

assert_platform() {
  [ "$(/usr/bin/uname -m)" = "arm64" ] || fail "本兼容层需要 Apple Silicon（M 系列芯片）Mac"
  local major
  major="$(/usr/bin/sw_vers -productVersion | /usr/bin/cut -d. -f1)"
  [[ "$major" =~ ^[0-9]+$ ]] && [ "$major" -ge 14 ] || fail "需要 macOS 14 Sonoma 或更新版本（推荐使用 macOS 15+）"
  /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1 || fail "未检测到 Rosetta 2，请先在终端执行 softwareupdate --install-rosetta 或按系统提示安装"
}

wine_busy() {
  local snapshot uid
  uid="$(/usr/bin/id -u)" || return 2
  snapshot="$(/bin/ps -ww -axo uid=,comm=)" || return 2
  [ -n "$snapshot" ] || return 2
  /usr/bin/awk -v uid="$uid" '
    $1 == uid {
      $1=""; sub(/^ +/, "")
      n=$0; sub(/^.*\//, "", n); sub(/^.*\\/, "", n)
      if (n ~ /^(wine|wine64|wine-preloader|wine64-preloader|wineserver|wineboot)(-.*)?$/ || n ~ /\.[eE][xX][eE]$/) found=1
    }
    END { exit found ? 0 : 1 }
  ' <<< "$snapshot"
}

assert_idle() {
  local status=0
  wine_busy || status=$?
  case "$status" in
    1) ;;
    0) fail "检测到正在运行的 Wine / 游戏 / 启动器进程，请先正常退出后再安装或启动" ;;
    *) fail "无法核验 Wine 进程状态，已停止操作" ;;
  esac
}

validate_path() {
  local path="$1" parent="$1" volume device info kind
  [[ "$path" = /* && "$path" != / && "$path" != *$'\n'* && "$path" != *$'\r'* && "$path" != *$'\t'* ]] || fail "请选择有效的完整安装路径"
  [ ! -L "$path" ] || fail "安装目录本身不能是符号链接"
  case "$path" in
    /Volumes/*)
      volume="${path#/Volumes/}"
      volume="/Volumes/${volume%%/*}"
      /usr/sbin/diskutil info -plist "$volume" >/dev/null 2>&1 || fail "外置磁盘未挂载，请先连接并解锁移动硬盘"
      ;;
  esac
  while [ ! -d "$parent" ]; do
    [ ! -e "$parent" ] || fail "安装路径的父级不是文件夹：$parent"
    parent="$(dirname "$parent")"
  done
  device="$(/bin/df -Pk "$parent" | /usr/bin/awk 'NR==2 {print $1}')"
  info="$(/usr/sbin/diskutil info -plist "$device")" || fail "无法确认目标磁盘格式，请选择本地 APFS 或 Mac OS 扩展（HFS+）卷"
  kind="$(/usr/bin/plutil -extract FilesystemType raw -o - - <<< "$info")" || fail "无法读取目标磁盘格式"
  case "$kind" in
    apfs|hfs) ;;
    *) fail "目标磁盘格式为 ${kind}。Wine 环境需要 APFS 或 Mac OS 扩展（HFS+）卷，不支持 exFAT / FAT / NTFS，本工具不会格式化磁盘" ;;
  esac
  [ "$(/usr/bin/plutil -extract WritableVolume raw -o - - <<< "$info")" = "true" ] || fail "目标磁盘为只读卷，请选择可写目录"
  [ -w "$parent" ] || fail "当前用户没有目录写入权限：$parent"
}

game_folder_name() {
  case "$1" in
    genshin)  echo "Genshin" ;;
    starrail) echo "StarRail" ;;
    zzz)      echo "ZZZ" ;;
    bh3)      echo "BH3" ;;
    petitplanet) echo "PetitPlanet" ;;
    *)        fail "未知游戏标识：$1" ;;
  esac
}

game_display_name() {
  case "$1" in
    genshin)  echo "原神" ;;
    starrail) echo "崩坏：星穹铁道" ;;
    zzz)      echo "绝区零" ;;
    bh3)      echo "崩坏3" ;;
    petitplanet) echo "星布谷地" ;;
    *)        fail "未知游戏标识：$1" ;;
  esac
}

game_launch_mode() {
  case "$1" in
    genshin)  echo "Genshin" ;;
    starrail) echo "StarRail" ;;
    zzz)      echo "ZZZ" ;;
    bh3)      echo "BH3" ;;
    petitplanet) echo "PetitPlanet" ;;
    *)        fail "未知游戏标识：$1" ;;
  esac
}

normalize_games() {
  local raw="${1:-genshin,starrail,zzz,bh3,petitplanet}" item out=""
  IFS=',' read -r -a parts <<< "$raw"
  for item in "${parts[@]}"; do
    item="$(printf '%s' "$item" | /usr/bin/tr '[:upper:]' '[:lower:]' | /usr/bin/tr -d '[:space:]')"
    case "$item" in
      genshin|starrail|zzz|bh3|petitplanet)
        case ",$out," in
          *",$item,"*) ;;
          *) out="${out:+${out},}${item}" ;;
        esac
        ;;
      "") ;;
      *) fail "不支持的游戏项：$item（支持 genshin,starrail,zzz,bh3,petitplanet）" ;;
    esac
  done
  [ -n "$out" ] || fail "至少需要启用一款游戏（原神 / 崩坏：星穹铁道 / 绝区零 / 崩坏3 / 星布谷地）"
  echo "$out"
}

resolve_wine_root() {
  local runtime_dir="$1" candidate external_file external_root
  # 支持本机 CrossOver 只读引用模式（不复制闭源文件，仅读取本机已安装的 CrossOver）
  external_file="$(dirname "$runtime_dir")/external-engine.path"
  if [ -f "$external_file" ] && [ ! -L "$external_file" ]; then
    external_root="$(/usr/bin/head -n 1 "$external_file")"
    if [ -x "$external_root/bin/wine" ] && [ -x "$external_root/bin/wineserver" ]; then
      echo "$external_root"
      return 0
    fi
  fi
  for candidate in \
    "$runtime_dir/Wine Devel.app/Contents/Resources/wine" \
    "$runtime_dir/Wine Staging.app/Contents/Resources/wine" \
    "$runtime_dir/Wine Stable.app/Contents/Resources/wine" \
    "$runtime_dir/wine"; do
    if [ -x "$candidate/bin/wine" ] && [ -x "$candidate/bin/wineserver" ]; then
      echo "$candidate"
      return 0
    fi
  done
  for candidate in "$runtime_dir"/*.app/Contents/Resources/wine; do
    if [ -x "$candidate/bin/wine" ] && [ -x "$candidate/bin/wineserver" ]; then
      echo "$candidate"
      return 0
    fi
  done
  return 1
}

resolve_wine_bin() {
  local wine_root="$1"
  if [ -x "$wine_root/bin/wineloader" ]; then
    echo "$wine_root/bin/wineloader"
  else
    echo "$wine_root/bin/wine"
  fi
}

clean_wine_env() {
  local key
  while IFS='=' read -r key _; do
    case "$key" in
      WINE*|HOYO_*|DYLD_*|MVK_*|MTL_*|VK_*|VULKAN_*|MOLTENVK_*|DXMT_*|D3DM_*|QT_*|QTWEBENGINE_*|QSG_*|QML*|ROSETTA_*|CX_*|ANGLE_*)
        unset "$key"
        ;;
    esac
  done < <(/usr/bin/env)
}

load_game_environment() {
  local runtime_dir="$1" prefix_dir="$2" profile_file="$3" force_backend="${4:-}"
  clean_wine_env
  if [ -f "$runtime_dir/environment.sh" ]; then
    # shellcheck disable=SC1090
    source "$runtime_dir/environment.sh"
  fi
  if [ -f "$profile_file" ]; then
    # shellcheck disable=SC1090
    source "$profile_file"
  fi
  if [ -n "$force_backend" ]; then
    HOYO_BACKEND="$force_backend"
  fi
  local state_key
  state_key="$(basename "$(dirname "$prefix_dir")")"
  # 隐藏设置里的自定义参数仅对自定义游戏（State/custom-*）生效，不影响内置米哈游游戏
  if [[ "$state_key" == custom-* ]]; then
    local geek_env_file
    geek_env_file="$(dirname "$(dirname "$(dirname "$prefix_dir")")")/State/geek-overrides.env"
    if [ -f "$geek_env_file" ] && [ ! -L "$geek_env_file" ]; then
      local gline gkey gval
      while IFS= read -r gline || [ -n "$gline" ]; do
        case "$gline" in ''|'#'*) continue ;; esac
        gkey="${gline%%=*}"
        gval="${gline#*=}"
        if [[ "$gkey" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] && [ "$gkey" != "DYLD_INSERT_LIBRARIES" ]; then
          export "${gkey}=${gval}"
        fi
      done < "$geek_env_file"
    fi
  fi
  export WINEPREFIX="$prefix_dir"
  export WINESERVER="$WINE_ROOT/bin/wineserver"
  export WINE_BIN="$(resolve_wine_bin "$WINE_ROOT")"
  if [ -x "$WINE_ROOT/bin/wineloader" ]; then
    export WINELOADER="$WINE_ROOT/bin/wineloader"
  fi
  export WINEARCH="${WINEARCH:-win64}"
  export WINE_PREFER_IPV4="${HOYO_PREFER_IPV4:-1}"
  export LANG="${LANG:-zh_CN.UTF-8}"
  export LC_ALL="${LC_ALL:-zh_CN.UTF-8}"
  # 性能无损优化：彻底关闭热路径调试日志、开启 Rosetta 2 AVX/AVX2、大地址空间、硬件视频解码与持久化 DXMT 着色器缓存
  export WINEDEBUG="${HOYO_WINEDEBUG:--all}"
  export ROSETTA_ADVERTISE_AVX=1
  export WINE_LARGE_ADDRESS_AWARE=1
  export GST_PLUGIN_FEATURE_RANK="atdec:MAX,avdec_h264:MAX"
  export MVK_CONFIG_LOG_LEVEL=0
  export MTL_CAPTURE_ENABLED=0
  export DXMT_LOG_LEVEL="${DXMT_LOG_LEVEL:-none}"
  export DXMT_SHADER_CACHE=1
  local cache_root game_dir_name
  cache_root="$(dirname "$(dirname "$(dirname "$prefix_dir")")")/Cache/dxmt-shaders"
  game_dir_name="$(basename "$(dirname "$prefix_dir")")"
  if [ -n "$game_dir_name" ] && mkdir -p "$cache_root/$game_dir_name" 2>/dev/null; then
    export DXMT_SHADER_CACHE_PATH="$cache_root/$game_dir_name"
  fi

  # 零注入安全约定：始终不设置 DYLD_INSERT_LIBRARIES 或任何游戏进程 Hook
  unset DYLD_INSERT_LIBRARIES

  local backend="${HOYO_BACKEND:-dxmt}"
  # 若用户选择 CrossOver（d3dmetal）且本机已安装 CrossOver，直接即时切换至本机 CrossOver 引擎，无需 2 分钟重装环境
  if [ "$backend" = "d3dmetal" ] && [ -d "$CROSSOVER_DEFAULT_ROOT/lib64/apple_gptk/wine" ] \
     && [ -x "$CROSSOVER_DEFAULT_ROOT/bin/wine" ] && [ -x "$CROSSOVER_DEFAULT_ROOT/bin/wineserver" ]; then
    WINE_ROOT="$CROSSOVER_DEFAULT_ROOT"
    export WINESERVER="$WINE_ROOT/bin/wineserver"
    export WINE_BIN="$(resolve_wine_bin "$WINE_ROOT")"
    if [ -x "$WINE_ROOT/bin/wineloader" ]; then
      export WINELOADER="$WINE_ROOT/bin/wineloader"
    else
      unset WINELOADER
    fi
  fi

  local is_crossover=0
  if [ -d "$WINE_ROOT/lib/dxmt" ] || [ -d "$WINE_ROOT/lib64/apple_gptk" ]; then
    is_crossover=1
    export CX_ROOT="$WINE_ROOT"
  fi

  if [ "$backend" = "wined3d" ]; then
    export WINEDLLOVERRIDES="d3d11,dxgi=b;winemetal=d"
    unset DXMT_METALFX_SPATIAL_SWAPCHAIN DXMT_CONFIG DXMT_CONFIG_FILE WINEDLLPATH
  elif [ "$backend" = "d3dmetal" ] && [ -d "$WINE_ROOT/lib64/apple_gptk/wine" ]; then
    # 纯净 Apple D3DMetal (Game Porting Toolkit 4)，启用 Metal 4 管线加速与官方 MetalFX
    export WINEDLLPATH="$WINE_ROOT/lib64/apple_gptk/wine"
    export DYLD_FALLBACK_LIBRARY_PATH="$WINE_ROOT/lib64/apple_gptk/external:$WINE_ROOT/lib64:$WINE_ROOT/lib:/usr/lib"
    if [ -f "$WINE_ROOT/lib64/apple_gptk/external/libd3dshared.dylib" ]; then
      export CX_APPLEGPTK_LIBD3DSHARED_PATH="$WINE_ROOT/lib64/apple_gptk/external/libd3dshared.dylib"
    fi
    # 使用 builtin (=b) 直接走 apple_gptk 官库，避免误加载旧前缀 system32 里的 DXMT DLL
    export WINEDLLOVERRIDES="d3d11,dxgi,d3d10,d3d12,nvapi64=b;winemetal=d"
    export D3DM_MTL4="${HOYO_D3DM_MTL4:-1}"
    export D3DM_SUPPORT_DXR=0
    export D3DM_ENABLE_METALFX="${HOYO_METALFX:-0}"
  else
    # 默认使用纯开源 DXMT（DirectX 11 -> Metal），配合 ProMotion 120Hz 帧率节奏
    if [ "$is_crossover" = 1 ] && [ -d "$WINE_ROOT/lib/dxmt" ]; then
      export WINEDLLPATH="$WINE_ROOT/lib/dxmt"
      export DYLD_FALLBACK_LIBRARY_PATH="$WINE_ROOT/lib64:$WINE_ROOT/lib:/usr/lib"
    fi
    export WINEDLLOVERRIDES="d3d11,dxgi,d3d10core,winemetal=b"
    local max_fps="${HOYO_DXMT_MAX_FPS:-120}"
    [[ "$max_fps" =~ ^[0-9]+$ ]] || max_fps="120"
    if [ "${HOYO_METALFX:-0}" = "1" ]; then
      export DXMT_METALFX_SPATIAL_SWAPCHAIN=1
      export DXMT_CONFIG="${DXMT_CONFIG:-d3d11.preferredMaxFrameRate=${max_fps};d3d11.metalSpatialUpscaleFactor=1.5;}"
    else
      unset DXMT_METALFX_SPATIAL_SWAPCHAIN
      export DXMT_CONFIG="${DXMT_CONFIG:-d3d11.preferredMaxFrameRate=${max_fps};}"
    fi
  fi

  if [ "${HOYO_MSYNC:-1}" = "1" ]; then
    export WINEMSYNC=1
    export WINEMSYNC_QLIMIT="${WINEMSYNC_QLIMIT:-256}"
  else
    unset WINEMSYNC WINEMSYNC_QLIMIT
  fi

  if [ "${HOYO_METAL_HUD:-0}" = "1" ]; then
    export MTL_HUD_ENABLED=1
  else
    unset MTL_HUD_ENABLED
  fi

  export MTL_DEBUG_LAYER=0
  export MTL_SHADER_VALIDATION=0
}

verify_runtime() {
  local runtime_root="$1"
  local wine_root
  wine_root="$(resolve_wine_root "$runtime_root/runtime")" || fail "缺少有效的开源 Wine 运行库"
  for name in environment.sh CORE-SHA256.txt PROFILE-SHA256.txt fonts.reg version.json; do
    [ -f "$runtime_root/$name" ] && [ ! -L "$runtime_root/$name" ] || fail "缺少运行库清单或配置：$name"
  done
  (cd "$runtime_root" && /usr/bin/shasum -a 256 -c PROFILE-SHA256.txt) >/dev/null || fail "运行库配置校验失败"
  if [ -f "$runtime_root/RUNTIME-SHA256.txt" ] && [ ! -f "$runtime_root/external-engine.path" ]; then
    (cd "$runtime_root/runtime" && /usr/bin/shasum -a 256 -c ../RUNTIME-SHA256.txt) >/dev/null || fail "运行库完整文件校验失败"
  fi
  (cd "$wine_root" && /usr/bin/shasum -a 256 -c "$runtime_root/CORE-SHA256.txt") >/dev/null || fail "核心运行库组件校验失败"
}

verify_installation() {
  local root="$1"
  local runtime_root="$root/Runtime"
  [ -f "$root/$MARKER_NAME" ] && [ ! -L "$root/$MARKER_NAME" ] || fail "这不是受 HoYo Wine 管理的安装目录"
  [ -f "$root/State/enabled-games" ] && [ ! -L "$root/State/enabled-games" ] || fail "缺少已启用游戏清单，请重新运行安装器修复"
  local wine_root
  wine_root="$(resolve_wine_root "$runtime_root/runtime")" || fail "运行库损坏或缺失，请重新运行安装器修复"
  (cd "$runtime_root" && /usr/bin/shasum -a 256 -c PROFILE-SHA256.txt) >/dev/null || fail "运行库配置已变动，请重新运行安装器修复"
  (cd "$wine_root" && /usr/bin/shasum -a 256 -c "$runtime_root/CORE-SHA256.txt") >/dev/null || fail "核心运行库校验失败，请重新运行安装器修复"

  local enabled game folder prefix dll is_external=0
  [ ! -f "$runtime_root/external-engine.path" ] || is_external=1
  enabled="$(/usr/bin/head -n 1 "$root/State/enabled-games")"
  IFS=',' read -r -a game_list <<< "$enabled"
  [ "${#game_list[@]}" -gt 0 ] || fail "未启用任何游戏"
  for game in "${game_list[@]}"; do
    folder="$(game_folder_name "$game")"
    prefix="$root/State/$game/prefix"
    [ -f "$prefix/system.reg" ] && [ ! -L "$prefix/system.reg" ] || fail "${game} 的 Wine Prefix 尚未初始化完成"
    [ "$(readlink "$prefix/dosdevices/c:")" = "../drive_c" ] || fail "${game} 的 Wine C: 相对映射异常"
    [ "$(readlink "$prefix/drive_c/HoYoGames")" = "../../../../Games" ] && [ -d "$prefix/drive_c/HoYoGames" ] || fail "${game} 的游戏目录映射异常"
    [ "$(readlink "$prefix/drive_c/HoYoPlay")" = "../../../../Launcher" ] && [ -d "$prefix/drive_c/HoYoPlay" ] || fail "${game} 的启动器目录映射异常"
    [ -d "$root/Games/$folder" ] && [ ! -L "$root/Games/$folder" ] || fail "缺少游戏存储目录：Games/$folder"
    if [ "$is_external" = 0 ]; then
      # 若该游戏已切换为即时 CrossOver D3DMetal 模式，允许 system32 移除旧 DXMT 副本
      local g_backend=""
      if [ -f "$root/State/$game/profile.env" ]; then
        g_backend="$(/usr/bin/awk -F '=' '/^HOYO_BACKEND=/{gsub(/"/,"",$2); print $2}' "$root/State/$game/profile.env" | /usr/bin/tail -n 1)"
      fi
      if [ "$g_backend" != "d3dmetal" ]; then
        for dll in d3d11.dll dxgi.dll winemetal.dll; do
          if [ -f "$wine_root/lib/wine/x86_64-windows/$dll" ]; then
            /usr/bin/cmp -s "$wine_root/lib/wine/x86_64-windows/$dll" "$prefix/drive_c/windows/system32/$dll" || fail "${game} 的 DXMT 组件不配套：${dll}"
          fi
        done
      fi
    fi
  done
}

find_game_executable() {
  local root="$1" game="$2" folder dir ldir cand found
  folder="$(game_folder_name "$game")"
  dir="$root/Games/$folder"
  ldir="$root/Launcher/games"
  case "$game" in
    genshin)
      for cand in \
        "$dir/YuanShen.exe" \
        "$dir/GenshinImpact.exe" \
        "$dir/Genshin Impact Game/YuanShen.exe" \
        "$dir/Genshin Impact Game/GenshinImpact.exe" \
        "$ldir/Genshin Impact Game/YuanShen.exe" \
        "$ldir/Genshin Impact Game/GenshinImpact.exe"; do
        [ -f "$cand" ] && { echo "$cand"; return 0; }
      done
      if [ -d "$dir" ]; then
        found="$(/usr/bin/find -P "$dir" -maxdepth 3 -type f \( -iname 'YuanShen.exe' -o -iname 'GenshinImpact.exe' \) -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      if [ -d "$ldir" ]; then
        found="$(/usr/bin/find -P "$ldir" -maxdepth 3 -type f \( -iname 'YuanShen.exe' -o -iname 'GenshinImpact.exe' \) -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      ;;
    starrail)
      for cand in \
        "$dir/StarRail.exe" \
        "$dir/Games/StarRail.exe" \
        "$dir/Star Rail/StarRail.exe" \
        "$dir/Star Rail Game/StarRail.exe" \
        "$ldir/Star Rail Game/StarRail.exe" \
        "$ldir/Star Rail/StarRail.exe"; do
        [ -f "$cand" ] && { echo "$cand"; return 0; }
      done
      if [ -d "$dir" ]; then
        found="$(/usr/bin/find -P "$dir" -maxdepth 3 -type f -iname 'StarRail.exe' -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      if [ -d "$ldir" ]; then
        found="$(/usr/bin/find -P "$ldir" -maxdepth 3 -type f -iname 'StarRail.exe' -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      ;;
    zzz)
      for cand in \
        "$dir/ZenlessZoneZero.exe" \
        "$dir/Games/ZenlessZoneZero.exe" \
        "$dir/ZenlessZoneZero Game/ZenlessZoneZero.exe" \
        "$ldir/ZenlessZoneZero Game/ZenlessZoneZero.exe"; do
        [ -f "$cand" ] && { echo "$cand"; return 0; }
      done
      if [ -d "$dir" ]; then
        found="$(/usr/bin/find -P "$dir" -maxdepth 3 -type f -iname 'ZenlessZoneZero.exe' -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      if [ -d "$ldir" ]; then
        found="$(/usr/bin/find -P "$ldir" -maxdepth 3 -type f -iname 'ZenlessZoneZero.exe' -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      ;;
    bh3)
      for cand in \
        "$dir/BH3.exe" \
        "$dir/Games/BH3.exe" \
        "$dir/Honkai Impact 3rd/BH3.exe" \
        "$dir/Honkai Impact 3rd/Games/BH3.exe" \
        "$dir/Honkai Impact 3rd Game/BH3.exe" \
        "$dir/Honkai Impact 3/Games/BH3.exe" \
        "$dir/BH3 Game/BH3.exe" \
        "$dir/崩坏3/BH3.exe" \
        "$dir/崩坏3/Games/BH3.exe" \
        "$ldir/Honkai Impact 3rd Game/BH3.exe" \
        "$ldir/Honkai Impact 3rd/Games/BH3.exe" \
        "$ldir/Honkai Impact 3rd/BH3.exe" \
        "$ldir/Honkai Impact 3/Games/BH3.exe" \
        "$ldir/崩坏3/Games/BH3.exe" \
        "$ldir/崩坏3/BH3.exe" \
        "$ldir/BH3/Games/BH3.exe" \
        "$ldir/BH3/BH3.exe"; do
        [ -f "$cand" ] && { echo "$cand"; return 0; }
      done
      if [ -d "$dir" ]; then
        found="$(/usr/bin/find -P "$dir" -maxdepth 3 -type f -iname 'BH3.exe' -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      if [ -d "$ldir" ]; then
        found="$(/usr/bin/find -P "$ldir" -maxdepth 3 -type f -iname 'BH3.exe' -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      ;;
    petitplanet)
      for cand in \
        "$dir/PetitPlanet.exe" \
        "$dir/Games/PetitPlanet.exe" \
        "$dir/PetitPlanet Game/PetitPlanet.exe" \
        "$ldir/PetitPlanet Game/PetitPlanet.exe" \
        "$ldir/PetitPlanet/PetitPlanet.exe"; do
        [ -f "$cand" ] && { echo "$cand"; return 0; }
      done
      if [ -d "$dir" ]; then
        found="$(/usr/bin/find -P "$dir" -maxdepth 3 -type f -iname 'PetitPlanet.exe' -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      if [ -d "$ldir" ]; then
        found="$(/usr/bin/find -P "$ldir" -maxdepth 3 -type f -iname 'PetitPlanet.exe' -print -quit 2>/dev/null || true)"
        [ -n "$found" ] && { echo "$found"; return 0; }
      fi
      ;;
  esac
  return 1
}

find_hoyoplay_executable() {
  local root="$1" cand official_ver
  # 米哈游启动器 launcher.exe 必须从外层 Launcher/launcher.exe 启动，
  # 它会自动拼接并拉起 Launcher/<version>/HYP.exe。
  for cand in \
    "$root/Launcher/launcher.exe" \
    "$root/Launcher/HoYoPlay/launcher.exe" \
    "$root/Launcher/miHoYo Launcher/launcher.exe"; do
    [ -f "$cand" ] && { echo "$cand"; return 0; }
  done
  if [ -f "$root/Launcher/.official-version" ] && [ ! -L "$root/Launcher/.official-version" ]; then
    official_ver="$(/usr/bin/head -n 1 "$root/Launcher/.official-version")"
    if [ -n "$official_ver" ] && [ -f "$root/Launcher/$official_ver/HYP.exe" ]; then
      echo "$root/Launcher/$official_ver/HYP.exe"
      return 0
    fi
  fi
  if [ -d "$root/Launcher" ]; then
    /usr/bin/find -P "$root/Launcher" -maxdepth 3 -type f -iname 'launcher.exe' -print -quit 2>/dev/null
  fi
}
