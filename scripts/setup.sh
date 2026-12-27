#!/bin/bash
# HoYo Wine 事务式安装与升级脚本
# 参考 Wine_Endfield 事务原子提交/回滚架构 + 开源 Wine + DXMT (DirectX 11 -> Metal)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd -P)"
RES="$SCRIPT_DIR"
DEST=""
GAMES_RAW="genshin,starrail,zzz,bh3,petitplanet"
REGION="cn"
BACKEND="dxmt"
RUNTIME_SOURCE="opensource"
CROSSOVER_ROOT="/Applications/CrossOver.app/Contents/SharedSupport/CrossOver"
INSTALLER_EXE=""
RUNTIME_ARCHIVE=""
WINE_ARCHIVE=""
DXMT_ARCHIVE=""
METAL_HUD="0"
METALFX="0"
MSYNC="1"
RETINA="1"
VERSION="Beta-3"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --res) RES="${2:?缺少 --res 参数}"; shift 2 ;;
    --dest) DEST="${2:?缺少 --dest 参数}"; shift 2 ;;
    --games) GAMES_RAW="${2:?缺少 --games 参数}"; shift 2 ;;
    --region) REGION="${2:?缺少 --region 参数}"; shift 2 ;;
    --backend) BACKEND="${2:?缺少 --backend 参数}"; shift 2 ;;
    --runtime-source) RUNTIME_SOURCE="${2:-opensource}"; shift 2 ;;
    --crossover-root) CROSSOVER_ROOT="${2:-/Applications/CrossOver.app/Contents/SharedSupport/CrossOver}"; shift 2 ;;
    --installer-exe) INSTALLER_EXE="${2:-}"; shift 2 ;;
    --runtime-archive) RUNTIME_ARCHIVE="${2:-}"; shift 2 ;;
    --wine-archive) WINE_ARCHIVE="${2:-}"; shift 2 ;;
    --dxmt-archive) DXMT_ARCHIVE="${2:-}"; shift 2 ;;
    --metal-hud) METAL_HUD="${2:-0}"; shift 2 ;;
    --metalfx) METALFX="${2:-0}"; shift 2 ;;
    --msync) MSYNC="${2:-1}"; shift 2 ;;
    --retina) RETINA="${2:-0}"; shift 2 ;;
    --version) VERSION="${2:-Beta-3}"; shift 2 ;;
    *) echo "✗ 未知参数：$1" >&2; exit 2 ;;
  esac
done

[ -n "$DEST" ] || { echo "✗ 请提供目标安装目录（--dest）" >&2; exit 2; }
RES="$(cd "$RES" && pwd -P)"
# shellcheck disable=SC1091
source "$RES/common.sh"

case "$REGION" in cn|os) ;; *) fail "区服参数无效：$REGION（支持 cn 或 os）" ;; esac
case "$BACKEND" in dxmt|d3dmetal|wined3d) ;; *) fail "图形后端无效：$BACKEND（支持 dxmt / d3dmetal / wined3d）" ;; esac
case "$RUNTIME_SOURCE" in opensource|crossover) ;; *) fail "运行库来源无效：$RUNTIME_SOURCE（支持 opensource 或 crossover）" ;; esac
GAMES_CSV="$(normalize_games "$GAMES_RAW")"
IFS=',' read -r -a GAMES_LIST <<< "$GAMES_CSV"

stage="检查系统与安装位置"
detail_log=""

report_failure() {
  local result="$1"
  [ "$result" != 0 ] || return 0
  printf '\n安装失败阶段：%s（退出码 %s）\n' "$stage" "$result" >&2
  if [ -n "$detail_log" ] && [ -f "$detail_log" ]; then
    printf '详细日志：%s\n' "$detail_log" >&2
    /usr/bin/tail -n 25 "$detail_log" >&2 || true
  fi
  echo "安装诊断结束。" >&2
}
trap 'report_failure "$?"' EXIT

printf '系统信息：macOS %s；架构 %s\n' "$(/usr/bin/sw_vers -productVersion)" "$(/usr/bin/uname -m)"
printf '启用游戏：%s；默认区服：%s；图形后端：%s\n' "$GAMES_CSV" "$REGION" "$BACKEND"
assert_platform
validate_path "$DEST"
assert_idle

if [ -e "$DEST" ]; then
  [ -d "$DEST" ] || fail "所选安装位置不是文件夹"
  if [ ! -f "$DEST/$MARKER_NAME" ]; then
    # 忽略 macOS 隐藏文件、主文件夹内置的 HoYo Wine.app / 源码目录，以及未安装前预写入的空壳目录，
    # 仅当存在真正无关的用户个人文件时才拒绝接管。
    unexpected_item="$(python3 - "$DEST" <<'PY'
import pathlib, sys
root = pathlib.Path(sys.argv[1])
ignored = {'.DS_Store', '.localized', 'HoYo Wine.app', '源码', 'HoYo Wine 源码'}
precreated_dirs = {'Games', 'State', 'Launcher', 'logs', 'Cache'}
for child in root.iterdir():
    if child.name in ignored:
        continue
    if child.is_dir() and not child.is_symlink() and child.name in precreated_dirs:
        # 仅允许空目录或只包含 profile.env / 空游戏子目录的预创建壳
        bad = False
        for sub in child.rglob('*'):
            if sub.name in ignored:
                continue
            if sub.is_dir():
                continue
            if child.name == 'State' and sub.name == 'profile.env':
                continue
            bad = True
            break
        if not bad:
            continue
    print(child.name)
    break
PY
)"
    [ -z "$unexpected_item" ] || fail "所选目录已有其他个人文件（${unexpected_item}）且不是本安装器管理的目录。请选择空文件夹，或已有的米游安装目录"
  fi
fi
[ ! -L "$DEST/$MARKER_NAME" ] || fail "安装标记不能是符号链接"

# 若未显式传入 --installer-exe 且目标尚无已提取的官方启动器，自动检查 App 内是否附带官方启动器安装包
if [ -z "$INSTALLER_EXE" ] && [ ! -f "$DEST/Launcher/launcher.exe" ] && [ -d "$RES/official-launcher" ]; then
  for bundled_exe in "$RES/official-launcher"/*.exe "$RES/official-launcher"/*.EXE; do
    if [ -f "$bundled_exe" ] && [ ! -L "$bundled_exe" ]; then
      INSTALLER_EXE="$bundled_exe"
      info "自动使用应用内置的官方启动器安装包：$(basename "$bundled_exe")"
      break
    fi
  done
fi

if [ -n "$INSTALLER_EXE" ] && [ -f "$DEST/Launcher/launcher.exe" ]; then
  INSTALLER_EXE=""
elif [ -n "$INSTALLER_EXE" ]; then
  [ -f "$INSTALLER_EXE" ] && [ ! -L "$INSTALLER_EXE" ] || fail "官方启动器安装包不存在或不可读取：$INSTALLER_EXE"
  case "$INSTALLER_EXE" in
    *.exe|*.EXE) ;;
    *) fail "官方启动器安装包必须是 Windows .exe 文件" ;;
  esac
fi

# 尝试使用原生二进制提供的 flock 独占锁，防止并发安装/运行破坏 Prefix
LOCK_BIN=""
if [ -x "$RES/../MacOS/HoYoCompatLauncher" ]; then
  LOCK_BIN="$RES/../MacOS/HoYoCompatLauncher"
fi

if [ "${HOYO_LOCK_HELD:-}" != "1" ] && [ -n "$LOCK_BIN" ]; then
  mkdir -p "$DEST"
  touch "$DEST/$MARKER_NAME"
  DEST="$(cd "$DEST" && pwd -P)"
  exec "$LOCK_BIN" --with-lock "$DEST" "$RES/setup.sh" \
    --res "$RES" --dest "$DEST" --games "$GAMES_CSV" --region "$REGION" \
    --backend "$BACKEND" --runtime-source "$RUNTIME_SOURCE" \
    --crossover-root "$CROSSOVER_ROOT" --installer-exe "$INSTALLER_EXE" \
    --runtime-archive "$RUNTIME_ARCHIVE" --wine-archive "$WINE_ARCHIVE" \
    --dxmt-archive "$DXMT_ARCHIVE" --metal-hud "$METAL_HUD" \
    --metalfx "$METALFX" --msync "$MSYNC" --retina "$RETINA" --version "$VERSION"
fi

mkdir -p "$DEST"
touch "$DEST/$MARKER_NAME"
DEST="$(cd "$DEST" && pwd -P)"

stage="检查安装目录与安全边界"
for name in Runtime State Games Launcher Apps Cache logs .runtime-backups; do
  [ ! -L "$DEST/$name" ] || fail "受保护目录不能是符号链接：$name"
  [ ! -e "$DEST/$name" ] || [ -d "$DEST/$name" ] || fail "受保护位置不是文件夹：$name"
done
for name in run.sh common.sh diagnose.sh cleanup.sh uninstall.sh test-installation.sh payload-manifest.tsv; do
  [ ! -L "$DEST/$name" ] || fail "安装脚本或清单不能是符号链接：$name"
done
for game in "${GAMES_LIST[@]}"; do
  if [ -e "$DEST/State/$game" ]; then
    [ -d "$DEST/State/$game" ] && [ ! -L "$DEST/State/$game" ] || fail "已有游戏环境目录不能是符号链接：State/$game"
    if [ -e "$DEST/State/$game/prefix" ]; then
      [ -d "$DEST/State/$game/prefix" ] && [ ! -L "$DEST/State/$game/prefix" ] || fail "已有 Wine Prefix 不能是符号链接：State/$game/prefix"
      for part in drive_c drive_c/windows drive_c/windows/system32 dosdevices system.reg user.reg userdef.reg; do
        [ ! -L "$DEST/State/$game/prefix/$part" ] || fail "已有 Wine 系统路径不能是符号链接：State/$game/prefix/$part"
      done
    fi
  fi
done

# 若未显式指定离线包，检查 app Resources 中是否内嵌了离线 payload-manifest.tsv
manifest="$RES/payload-manifest.tsv"
embedded_archive=""
if [ "$RUNTIME_SOURCE" != "crossover" ] && [ -z "$RUNTIME_ARCHIVE" ] && [ -f "$manifest" ]; then
  /usr/bin/awk -F '\t' '
    $1=="format" && NF==2 && $2=="1" {f++;next}
    $1=="version" && NF==2 && $2 ~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/ {v++;next}
    $1=="payload" && NF==4 && $2=="Runtime" && $4 ~ /^[0-9a-f]+$/ && length($4)==64 {p++;next}
    {bad=1} END {exit bad || f!=1 || v!=1 || p!=1}' "$manifest" || fail "内嵌运行库清单格式无效"
  VERSION="$(/usr/bin/awk -F '\t' '$1=="version" {print $2}' "$manifest")"
  archive_name="$(/usr/bin/awk -F '\t' '$1=="payload" {print $3}' "$manifest")"
  archive_hash="$(/usr/bin/awk -F '\t' '$1=="payload" {print $4}' "$manifest")"
  embedded_archive="$RES/$archive_name"
  [ -f "$embedded_archive" ] || fail "缺少内嵌运行库压缩包：$archive_name"
  [ "$(/usr/bin/shasum -a 256 "$embedded_archive" | /usr/bin/awk '{print $1}')" = "$archive_hash" ] || fail "内嵌运行库 SHA-256 校验失败"
  RUNTIME_ARCHIVE="$embedded_archive"
fi

# 检查可用磁盘空间（至少预留 2.5 GB 给运行库、Wine Prefix 与事务副本）
free_kb="$(/bin/df -Pk "$DEST" | /usr/bin/awk 'NR==2 {print $4}')"
required_kb=2621440
if [ -d "$DEST/State" ]; then
  state_kb="$(/usr/bin/du -sk "$DEST/State" | /usr/bin/awk '{print $1}')"
  required_kb=$((required_kb + state_kb))
fi
[ "$free_kb" -ge "$required_kb" ] || fail "可用磁盘空间不足：至少需要约 $(( (required_kb + 1048575) / 1048576 )) GB；游戏本体空间另行由官方启动器检查"

mkdir -p "$DEST/logs" "$DEST/Cache/downloads"
work="$(mktemp -d "$DEST/.setup-work.XXXXXX")"
mkdir -p "$work/new/State" "$work/new/Apps" "$work/backup"

touched=()
committed=0
wine_started=0
created_dirs=()

cleanup() {
  local result=$? i name busy_status=0 cleanup_note=""
  trap - EXIT
  if [ "$committed" != 1 ] && [ "$result" = 0 ]; then result=1; fi
  report_failure "$result"
  if [ "$wine_started" = 1 ]; then
    wine_busy || busy_status=$?
    if [ "$busy_status" != 1 ]; then
      echo "⚠ Wine 尚未完全退出，保留准备目录供排查：${work}；未切换安装。请退出后重试。" >&2
      exit 1
    fi
  fi
  if [ "$committed" = 0 ]; then
    for (( i=${#touched[@]}-1; i>=0; i-- )); do
      name="${touched[$i]}"
      rm -rf "$DEST/$name"
      [ ! -e "$work/backup/$name" ] && [ ! -L "$work/backup/$name" ] || mv "$work/backup/$name" "$DEST/$name"
    done
    for (( i=${#created_dirs[@]}-1; i>=0; i-- )); do
      rmdir "${created_dirs[$i]}" 2>/dev/null || true
    done
    echo "安装未完成，原有运行环境与游戏文件已完整保留或回滚；排除原因后可在同一目录重试。" >&2
  elif [ -n "$(/bin/ls -A "$work/backup")" ]; then
    local backup="$DEST/.runtime-backups/$(date +%Y%m%d-%H%M%S)-$$"
    if mkdir -p "$DEST/.runtime-backups" && touch "$work/backup/.hoyo-backup-v1" && mv "$work/backup" "$backup"; then
      info "已暂存待清理的旧版本备份：$backup"
    else
      cleanup_note="清理提醒：新环境已安装成功，旧版本暂存失败，已保留现场：$work"
    fi
  fi
  if [ "$committed" = 1 ] && [ "$result" = 0 ]; then
    if [ -z "$cleanup_note" ] && ! rm -rf "$work"; then
      cleanup_note="清理提醒：新环境已安装成功，临时目录未完全移除：$work"
    fi
    if ! /bin/bash "$RES/cleanup.sh" "$DEST" >"$DEST/logs/installer-cleanup.log" 2>&1; then
      echo "清理提醒：新环境已安装成功，部分旧备份清理未完成，详见 logs/installer-cleanup.log。"
    fi
    if [ -n "$cleanup_note" ]; then
      echo "$cleanup_note"
      echo "$cleanup_note" >>"$DEST/logs/installer-cleanup.log" || true
    fi
    cat "$DEST/logs/installer-cleanup.log" || true
    ok "HoYo Wine ${VERSION} 安装完成！"
  else
    rm -rf "$work"
  fi
  exit "$result"
}
trap cleanup EXIT

download_asset() {
  local filename="$1" url="$2" expected_sha="$3"
  local cached="$DEST/Cache/downloads/$filename"
  if [ ! -f "$cached" ]; then
    info "正在从开源上游下载 ${filename}……"
    /usr/bin/curl --fail --location --retry 3 --connect-timeout 20 --proto '=https' \
      "$url" -o "$cached.part"
    mv "$cached.part" "$cached"
  else
    info "复用本地缓存：${filename}"
  fi
  if [ -n "$expected_sha" ]; then
    local actual
    actual="$(/usr/bin/shasum -a 256 "$cached" | /usr/bin/awk '{print $1}')"
    if [ "$actual" != "$expected_sha" ]; then
      rm -f "$cached"
      fail "${filename} SHA-256 校验失败（期望 ${expected_sha}，实际 ${actual}），已清除损坏缓存请重试"
    fi
  fi
  echo "$cached"
}

stage="准备开源 Wine 与 DXMT 运行库"
RUNTIME_NEW="$work/new/Runtime"

if [ "$RUNTIME_SOURCE" = "crossover" ]; then
  [ -x "$CROSSOVER_ROOT/bin/wine" ] && [ -x "$CROSSOVER_ROOT/bin/wineserver" ] || fail "未检测到本机 CrossOver 引擎：$CROSSOVER_ROOT"
  info "正在只读引用本机 CrossOver 引擎（不复制闭源文件，零注入纯净模式）……"
  mkdir -p "$RUNTIME_NEW/runtime" "$RUNTIME_NEW/licenses"
  printf '%s\n' "$CROSSOVER_ROOT" > "$RUNTIME_NEW/external-engine.path"
  cp "$RES/fonts.reg" "$RUNTIME_NEW/fonts.reg"
  [ ! -d "$RES/licenses" ] || /usr/bin/ditto "$RES/licenses" "$RUNTIME_NEW/licenses"
  cat >"$RUNTIME_NEW/environment.sh" <<'EOF'
#!/bin/bash
# 本机 CrossOver 引擎只读引用配置（纯净 DXMT / Apple D3DMetal，绝不注入任何第三方修改库）
export WINEARCH=win64
export WINEMSYNC=1
export WINEDEBUG=-all,err+all
export MTL_DEBUG_LAYER=0
export MTL_SHADER_VALIDATION=0
EOF
  chmod 755 "$RUNTIME_NEW/environment.sh"
  cat >"$RUNTIME_NEW/version.json" <<EOF
{
  "version": "${VERSION}",
  "runtime_source": "crossover-external",
  "wine_source": "Local CrossOver Wine Engine",
  "dxmt_source": "DXMT + Apple D3DMetal (Read-only Reference)",
  "created_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF
  WINE_ROOT="$CROSSOVER_ROOT"
  python3 - "$RUNTIME_NEW" "$WINE_ROOT" <<'PY'
import hashlib, pathlib, sys
runtime_new = pathlib.Path(sys.argv[1])
wine_root = pathlib.Path(sys.argv[2])
def sha256(p: pathlib.Path) -> str:
    h = hashlib.sha256()
    with p.open('rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()
core_candidates = ['bin/wineloader' if (wine_root / 'bin/wineloader').is_file() else 'bin/wine', 'bin/wineserver']
for rel in ['lib/dxmt/x86_64-windows/d3d11.dll', 'lib/dxmt/x86_64-windows/dxgi.dll', 'lib/dxmt/x86_64-windows/winemetal.dll']:
    if (wine_root / rel).is_file():
        core_candidates.append(rel)
(runtime_new / 'CORE-SHA256.txt').write_text(''.join(f'{sha256(wine_root / rel)}  ./{rel}\n' for rel in core_candidates))
profile_files = ['environment.sh', 'fonts.reg', 'version.json', 'CORE-SHA256.txt', 'external-engine.path']
(runtime_new / 'PROFILE-SHA256.txt').write_text(''.join(f'{sha256(runtime_new / name)}  ./{name}\n' for name in profile_files))
PY
  RUNTIME_HASH="$(/usr/bin/shasum -a 256 "$RUNTIME_NEW/CORE-SHA256.txt" | /usr/bin/awk '{print $1}')"
elif [ -n "$RUNTIME_ARCHIVE" ]; then
  info "正在验证并解压离线运行库包：$(basename "$RUNTIME_ARCHIVE")"
  /usr/bin/tar -tf "$RUNTIME_ARCHIVE" | /usr/bin/awk '
    /^\// || /(^|\/)\.\.(\/|$)/ {bad=1}
    $0!="Runtime" && $0!="Runtime/" && index($0,"Runtime/")!=1 {bad=1}
    /^Runtime\/(State|Games|Launcher|prefix)(\/|$)/ {bad=1}
    END {exit bad}' || fail "离线运行库归档目录结构不合法"
  /usr/bin/tar -xf "$RUNTIME_ARCHIVE" -C "$work/new"
  stage="校验离线运行库"
  detail_log="$DEST/logs/installer-verify.log"
  (verify_runtime "$RUNTIME_NEW") >"$detail_log" 2>&1
  detail_log=""
  if [ -f "$RES/ws2_32-prefer-ipv4.so" ] && [ ! -L "$RES/ws2_32-prefer-ipv4.so" ]; then
    ov_wine="$(resolve_wine_root "$RUNTIME_NEW/runtime" || true)"
    if [ -n "$ov_wine" ] && [ -f "$ov_wine/lib/wine/x86_64-unix/ws2_32.so" ] \
       && { ! /usr/bin/strings "$ov_wine/lib/wine/x86_64-unix/ws2_32.so" 2>/dev/null | /usr/bin/grep -q 'WINE_PREFER_IPV4' \
         || ! /usr/bin/strings "$ov_wine/lib/wine/x86_64-unix/ws2_32.so" 2>/dev/null | /usr/bin/grep -q 'WINE_CEF_IN_PROCESS_GPU'; }; then
      cp -f "$RES/ws2_32-prefer-ipv4.so" "$ov_wine/lib/wine/x86_64-unix/ws2_32.so"
      chmod 755 "$ov_wine/lib/wine/x86_64-unix/ws2_32.so"
      /usr/bin/codesign --force --sign - --timestamp=none "$ov_wine/lib/wine/x86_64-unix/ws2_32.so" >/dev/null 2>&1 || true
      python3 - "$RUNTIME_NEW" "$ov_wine" <<'PY'
import hashlib, pathlib, sys
runtime_root = pathlib.Path(sys.argv[1])
wine_root = pathlib.Path(sys.argv[2])
def sha256(p: pathlib.Path) -> str:
    h = hashlib.sha256()
    with p.open('rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()
ws = wine_root / 'lib/wine/x86_64-unix/ws2_32.so'
ws_h = sha256(ws)
for name, rel in [('CORE-SHA256.txt', './lib/wine/x86_64-unix/ws2_32.so'),
                  ('RUNTIME-SHA256.txt', './' + ws.relative_to(runtime_root / 'runtime').as_posix())]:
    f = runtime_root / name
    if f.is_file():
        lines = [l for l in f.read_text().splitlines() if not l.endswith('  ' + rel)]
        lines.append(f'{ws_h}  {rel}')
        f.write_text('\n'.join(sorted(lines)) + '\n')
pf = runtime_root / 'PROFILE-SHA256.txt'
if pf.is_file():
    pf.write_text(''.join(
        f'{sha256(runtime_root / n)}  ./{n}\n'
        for n in ('environment.sh', 'fonts.reg', 'version.json', 'CORE-SHA256.txt')
        if (runtime_root / n).is_file()))
PY
    fi
  fi
  RUNTIME_HASH="$(/usr/bin/shasum -a 256 "$RUNTIME_ARCHIVE" | /usr/bin/awk '{print $1}')"
else
  mkdir -p "$RUNTIME_NEW/runtime" "$RUNTIME_NEW/licenses"
  if [ -n "$WINE_ARCHIVE" ]; then
    [ -f "$WINE_ARCHIVE" ] || fail "本地 Wine 压缩包不存在：$WINE_ARCHIVE"
    wine_pkg="$WINE_ARCHIVE"
  else
    wine_pkg="$(download_asset "wine-devel-${DEFAULT_WINE_VERSION}-macos-x64.tar.xz" "$DEFAULT_WINE_URL" "$DEFAULT_WINE_SHA256")"
  fi

  if [ -n "$DXMT_ARCHIVE" ]; then
    [ -f "$DXMT_ARCHIVE" ] || fail "本地 DXMT 压缩包不存在：$DXMT_ARCHIVE"
    dxmt_pkg="$DXMT_ARCHIVE"
  else
    dxmt_pkg="$(download_asset "dxmt-${DEFAULT_DXMT_VERSION}-builtin.tar.gz" "$DEFAULT_DXMT_URL" "$DEFAULT_DXMT_SHA256")"
  fi

  info "正在解压开源 Wine 运行库……"
  detail_log="$DEST/logs/installer-extract.log"
  /usr/bin/tar -xf "$wine_pkg" -C "$RUNTIME_NEW/runtime" >"$detail_log" 2>&1
  WINE_ROOT="$(resolve_wine_root "$RUNTIME_NEW/runtime")" || fail "解压后的 Wine 包中未找到 bin/wine 与 bin/wineserver"

  info "正在安装开源 DXMT（DirectX 11 -> Metal）图形翻译层……"
  dxmt_stage="$work/dxmt-stage"
  mkdir -p "$dxmt_stage"
  /usr/bin/tar -xf "$dxmt_pkg" -C "$dxmt_stage" >>"$detail_log" 2>&1
  detail_log=""

  dxmt_win_dir="$(/usr/bin/find "$dxmt_stage" -type d -name 'x86_64-windows' -print -quit)"
  dxmt_unix_dir="$(/usr/bin/find "$dxmt_stage" -type d -name 'x86_64-unix' -print -quit)"
  [ -n "$dxmt_win_dir" ] || fail "DXMT 压缩包中缺少 x86_64-windows 目录"
  mkdir -p "$WINE_ROOT/lib/wine/x86_64-windows" "$WINE_ROOT/lib/wine/x86_64-unix"
  for dll in d3d11.dll dxgi.dll winemetal.dll; do
    [ -f "$dxmt_win_dir/$dll" ] || fail "DXMT 压缩包缺少组件：$dll"
    cp -f "$dxmt_win_dir/$dll" "$WINE_ROOT/lib/wine/x86_64-windows/$dll"
  done
  if [ -n "$dxmt_unix_dir" ] && [ -f "$dxmt_unix_dir/winemetal.so" ]; then
    cp -f "$dxmt_unix_dir/winemetal.so" "$WINE_ROOT/lib/wine/x86_64-unix/winemetal.so"
  fi

  cp "$RES/fonts.reg" "$RUNTIME_NEW/fonts.reg"
  [ ! -d "$RES/licenses" ] || /usr/bin/ditto "$RES/licenses" "$RUNTIME_NEW/licenses"

  cat >"$RUNTIME_NEW/environment.sh" <<'EOF'
#!/bin/bash
# HoYo Wine 默认运行时环境（可由每个游戏的 State/<game>/profile.env 覆盖）
export WINEARCH=win64
export WINEMSYNC=1
export WINEDEBUG=-all,err+all
export MTL_DEBUG_LAYER=0
export MTL_SHADER_VALIDATION=0
EOF
  chmod 755 "$RUNTIME_NEW/environment.sh"

  cat >"$RUNTIME_NEW/version.json" <<EOF
{
  "version": "${VERSION}",
  "wine_source": "$(basename "$wine_pkg")",
  "dxmt_source": "$(basename "$dxmt_pkg")",
  "created_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF

  stage="生成运行库校验清单"
  python3 - "$RUNTIME_NEW" "$WINE_ROOT" <<'PY'
import hashlib, pathlib, sys
runtime_new = pathlib.Path(sys.argv[1])
wine_root = pathlib.Path(sys.argv[2])

def sha256(p: pathlib.Path) -> str:
    h = hashlib.sha256()
    with p.open('rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()

runtime_tree = runtime_new / 'runtime'
runtime_lines = []
for p in sorted(runtime_tree.rglob('*')):
    if p.is_file() and not p.is_symlink():
        rel = p.relative_to(runtime_tree).as_posix()
        runtime_lines.append(f'{sha256(p)}  ./{rel}')
(runtime_new / 'RUNTIME-SHA256.txt').write_text('\n'.join(runtime_lines) + '\n')

core_candidates = [
    'bin/wine', 'bin/wineserver',
    'lib/wine/x86_64-windows/d3d11.dll',
    'lib/wine/x86_64-windows/dxgi.dll',
    'lib/wine/x86_64-windows/winemetal.dll',
]
if (wine_root / 'lib/wine/x86_64-unix/winemetal.so').is_file():
    core_candidates.append('lib/wine/x86_64-unix/winemetal.so')
core_lines = [f'{sha256(wine_root / rel)}  ./{rel}' for rel in core_candidates if (wine_root / rel).is_file()]
(runtime_new / 'CORE-SHA256.txt').write_text('\n'.join(core_lines) + '\n')

profile_files = ['environment.sh', 'fonts.reg', 'version.json', 'CORE-SHA256.txt']
profile_lines = [f'{sha256(runtime_new / name)}  ./{name}' for name in profile_files]
(runtime_new / 'PROFILE-SHA256.txt').write_text('\n'.join(profile_lines) + '\n')
PY
  RUNTIME_HASH="$(/usr/bin/shasum -a 256 "$RUNTIME_NEW/CORE-SHA256.txt" | /usr/bin/awk '{print $1}')"
fi

WINE_ROOT="$(resolve_wine_root "$RUNTIME_NEW/runtime")" || fail "运行库目录中找不到 Wine 可执行文件"
if [ -d "$RES/protonextras" ] && [ -f "$RES/protonextras/steam64.exe" ] && [ ! -f "$RUNTIME_NEW/protonextras/steam64.exe" ]; then
  mkdir -p "$RUNTIME_NEW/protonextras"
  for pf in steam64.exe steam32.exe lsteamclient64.dll lsteamclient32.dll; do
    [ ! -f "$RES/protonextras/$pf" ] || cp -f "$RES/protonextras/$pf" "$RUNTIME_NEW/protonextras/$pf"
  done
fi
if [ -d "$RES/jadeite" ] && [ -f "$RES/jadeite/jadeite.exe" ] && [ ! -f "$RUNTIME_NEW/jadeite/jadeite.exe" ]; then
  mkdir -p "$RUNTIME_NEW/jadeite"
  for jf in jadeite.exe game_payload.dll launcher_payload.dll LICENSE.txt; do
    [ ! -f "$RES/jadeite/$jf" ] || cp -f "$RES/jadeite/$jf" "$RUNTIME_NEW/jadeite/$jf"
  done
fi
if [ -f "$RES/hoyowine-startup-helper" ] && [ ! -L "$RES/hoyowine-startup-helper" ] && [ ! -f "$RUNTIME_NEW/hoyowine-startup-helper" ]; then
  cp -f "$RES/hoyowine-startup-helper" "$RUNTIME_NEW/hoyowine-startup-helper"
  chmod 755 "$RUNTIME_NEW/hoyowine-startup-helper"
fi
printf '%s %s\n' "$VERSION" "$RUNTIME_HASH" > "$RUNTIME_NEW/.payload-id"

stage="准备游戏目录与官方启动器存储"
for d in "$DEST/Games" "$DEST/Launcher" "$DEST/Launcher/Installers"; do
  if [ ! -d "$d" ]; then
    mkdir -p "$d"
    created_dirs+=("$d")
  fi
done
for game in "${GAMES_LIST[@]}"; do
  folder="$(game_folder_name "$game")"
  if [ ! -d "$DEST/Games/$folder" ]; then
    mkdir -p "$DEST/Games/$folder"
    created_dirs+=("$DEST/Games/$folder")
  fi
done

if [ -n "$INSTALLER_EXE" ] && [ -f "$DEST/Launcher/launcher.exe" ]; then
  info "已检测到现有官方米哈游启动器（原神 / 星穹铁道 / 绝区零 / 崩坏3 共用），跳过重复解包以保护已下载游戏"
elif [ -n "$INSTALLER_EXE" ]; then
  stage="原样提取官方米哈游启动器（零篡改）"
  info "正在分析官方安装包结构（不修改任何官方文件，不代签协议）：$(basename "$INSTALLER_EXE")"
  detail_log="$DEST/logs/installer-extract.log"
  mkdir -p "$work/official-extract"
  extract_status=0
  python3 - "$INSTALLER_EXE" "$work/official-extract" >"$detail_log" 2>&1 <<'PY' || extract_status=$?
import os, pathlib, shutil, struct, subprocess, sys, tempfile

exe_path = pathlib.Path(sys.argv[1])
out_dir = pathlib.Path(sys.argv[2])
sig = b"7z\xbc\xaf\x27\x1c"
data = exe_path.read_bytes()

# 查找尾部有效的 7z 归档（米哈游官方 HoYoPlay/绝区零/原神/星铁安装包采用 PE + 内嵌标准 7z）
offsets = []
pos = 0
while True:
    i = data.find(sig, pos)
    if i == -1:
        break
    offsets.append(i)
    pos = i + 1

extracted = False
for off in reversed(offsets):
    if off + 32 > len(data):
        continue
    ver_maj, ver_min, start_crc, next_off, next_size, next_crc = struct.unpack("<BBIQQI", data[off + 6:off + 32])
    total = 32 + next_off + next_size
    if total <= 32 or off + total > len(data):
        continue
    with tempfile.NamedTemporaryFile(suffix=".7z", delete=False) as tf:
        tf.write(data[off:off + total])
        tmp_7z = tf.name
    try:
        listing = subprocess.check_output(["/usr/bin/tar", "-tf", tmp_7z], text=True, stderr=subprocess.STDOUT)
        entries = [l.strip() for l in listing.splitlines() if l.strip()]
        if any(e.lower().endswith("/launcher.exe") or e.lower() == "launcher.exe" for e in entries):
            # 安全路径防穿越检查
            for e in entries:
                p = pathlib.PurePosixPath(e)
                assert not p.is_absolute() and ".." not in p.parts, f"Unsafe archive path: {e}"
            subprocess.check_call(["/usr/bin/tar", "-xf", tmp_7z, "-C", str(out_dir)])
            print(f"Extracted {len(entries)} official launcher files from 7z offset {hex(off)}")
            extracted = True
            break
    except Exception as exc:
        print(f"Offset {hex(off)} skipped: {exc}")
    finally:
        if os.path.exists(tmp_7z):
            os.unlink(tmp_7z)

if not extracted:
    print("NO_EMBEDDED_HOYOPLAY_7Z")
    sys.exit(3)
PY
  detail_log=""
  if [ "$extract_status" = 0 ]; then
    version_dirs=()
    for item in "$work/official-extract"/*; do
      if [ -d "$item" ] && [ -f "$item/launcher.exe" ] && [ -f "$item/HYP.exe" ]; then
        version_dirs+=("$item")
      fi
    done
    if [ "${#version_dirs[@]}" = 1 ]; then
      official_ver="$(basename "${version_dirs[0]}")"
      info "成功原样提取官方米哈游启动器版本：${official_ver}（兼容原神 / 星穹铁道 / 绝区零）"
      mkdir -p "$work/new/Launcher"
      [ ! -d "$DEST/Launcher" ] || /usr/bin/ditto "$DEST/Launcher" "$work/new/Launcher"
      rm -rf "$work/new/Launcher/$official_ver"
      mv "${version_dirs[0]}" "$work/new/Launcher/$official_ver"
      cp -f "$work/new/Launcher/$official_ver/launcher.exe" "$work/new/Launcher/launcher.exe"
      [ ! -f "$work/official-extract/vc_redist.x64.exe" ] || cp -f "$work/official-extract/vc_redist.x64.exe" "$work/new/Launcher/vc_redist.x64.exe"
      printf '%s\n' "$official_ver" > "$work/new/Launcher/.official-version"
      rm -f "$work/new/Launcher/.pending-installer"
    else
      warn "未发现唯一版本目录，保留原始 EXE 供 Wine 内手动安装"
      base_exe="$(basename "$INSTALLER_EXE")"
      cp -f "$INSTALLER_EXE" "$DEST/Launcher/Installers/$base_exe"
      printf '%s\n' "$base_exe" > "$DEST/Launcher/.pending-installer"
    fi
  else
    info "该安装包不是内嵌 7z 结构，已缓存至 Launcher/Installers/，可在 Wine 中按官方界面正常安装"
    base_exe="$(basename "$INSTALLER_EXE")"
    cp -f "$INSTALLER_EXE" "$DEST/Launcher/Installers/$base_exe"
    printf '%s\n' "$base_exe" > "$DEST/Launcher/.pending-installer"
  fi
fi

# 保留其他未本次变更但先前已存在的游戏与自定义游戏 State 目录及隐藏配置
if [ -d "$DEST/State" ]; then
  for existing in "$DEST/State"/*; do
    [ -e "$existing" ] && [ ! -L "$existing" ] || continue
    gname="$(basename "$existing")"
    if [ -d "$existing" ]; then
      case "$gname" in
        genshin|starrail|zzz|bh3|petitplanet|custom-*)
          /usr/bin/ditto "$existing" "$work/new/State/$gname"
          ;;
      esac
    elif [ -f "$existing" ]; then
      case "$gname" in
        custom-games.tsv|geek-overrides.env)
          cp -f "$existing" "$work/new/State/$gname"
          ;;
      esac
    fi
  done
fi

# 合并历史已启用游戏列表，避免增量安装时丢失之前配置的游戏
final_games="$GAMES_CSV"
if [ -f "$DEST/State/enabled-games" ] && [ ! -L "$DEST/State/enabled-games" ]; then
  prev_games="$(/usr/bin/head -n 1 "$DEST/State/enabled-games" || true)"
  if [ -n "$prev_games" ]; then
    final_games="$(normalize_games "${prev_games},${GAMES_CSV}")"
  fi
fi
IFS=',' read -r -a FINAL_GAMES_LIST <<< "$final_games"

stage="初始化各游戏独立 Wine Prefix"
detail_log="$DEST/logs/installer-prefix.log"
: >"$detail_log"
wine_started=1

# APFS 秒级克隆加速：全新部署多款游戏时，只执行一次完整 wineboot + 字体/光标预配置模板，再按 Copy-on-Write 克隆给其余新游戏
TEMPLATE_PREFIX=""
init_template_prefix() {
  local tpl="$work/template-prefix"
  local tpl_profile="$work/template-profile.env"
  mkdir -p "$tpl/drive_c" "$tpl/dosdevices"
  ln -s "../drive_c" "$tpl/dosdevices/c:"
  ln -s "$DEST/Games" "$tpl/drive_c/HoYoGames"
  ln -s "$DEST/Launcher" "$tpl/drive_c/HoYoPlay"
  cat >"$tpl_profile" <<EOF
HOYO_GAME="template"
HOYO_REGION="${REGION}"
HOYO_BACKEND="${BACKEND}"
HOYO_METAL_HUD="${METAL_HUD}"
HOYO_METALFX="${METALFX}"
HOYO_MSYNC="${MSYNC}"
HOYO_RETINA="${RETINA}"
HOYO_EXTRA_ARGS=""
EOF
  info "正在初始化通用 Wine 容器模板（后续新游戏将秒级克隆）……"
  load_game_environment "$RUNTIME_NEW" "$tpl" "$tpl_profile"
  WINEDLLOVERRIDES="${WINEDLLOVERRIDES};mscoree,mshtml=" \
    "$WINE_BIN" wineboot.exe -u >>"$detail_log" 2>&1
  "$WINE_ROOT/bin/wineserver" -w >>"$detail_log" 2>&1

  mkdir -p "$tpl/drive_c/windows/system32"
  if [ "$RUNTIME_SOURCE" != "crossover" ]; then
    for dll in d3d11.dll dxgi.dll d3d10core.dll winemetal.dll nvapi64.dll nvngx.dll; do
      if [ -f "$WINE_ROOT/lib/wine/x86_64-windows/$dll" ]; then
        rm -f "$tpl/drive_c/windows/system32/$dll"
        cp "$WINE_ROOT/lib/wine/x86_64-windows/$dll" "$tpl/drive_c/windows/system32/$dll"
      fi
    done
  fi

  local want_retina="n"
  [ "${RETINA:-1}" = "1" ] && want_retina="y"
  local tpl_reg="$work/template-init.reg"
  cat >"$tpl_reg" <<EOF
Windows Registry Editor Version 5.00

[HKEY_CURRENT_USER\\Software\\Wine\\Mac Driver]
"RetinaMode"="${want_retina}"
"CaptureDisplaysForFullscreen"="n"
"EnableAppNap"="n"
"UseConfinementCursorClipping"="y"
"CursorClippingLocksWindows"="y"
"LeftOptionIsAlt"="y"

[HKEY_CURRENT_USER\\Software\\Wine\\DirectInput]
"MouseWarpOverride"="force"
EOF
  "$WINE_BIN" reg.exe import "$RUNTIME_NEW/fonts.reg" >>"$detail_log" 2>&1
  "$WINE_BIN" reg.exe import "$tpl_reg" >>"$detail_log" 2>&1
  "$WINE_ROOT/bin/wineserver" -w >>"$detail_log" 2>&1
  printf '%s-g1-clipy-warpforce-optalt-zfsw1-v6\n' "$want_retina" > "$tpl/.macdrv-state"
  TEMPLATE_PREFIX="$tpl"
}

for game in "${FINAL_GAMES_LIST[@]}"; do
  title="$(game_display_name "$game")"
  state_dir="$work/new/State/$game"
  prefix="$state_dir/prefix"
  profile_file="$state_dir/profile.env"
  mkdir -p "$state_dir"

  # 写入/更新游戏级渲染配置文件（若是未选中的旧游戏且已有配置，则保留原配置）
  is_selected=0
  for sel in "${GAMES_LIST[@]}"; do
    [ "$sel" != "$game" ] || is_selected=1
  done
  if [ "$is_selected" = 1 ] || [ ! -f "$profile_file" ]; then
    cat >"$profile_file" <<EOF
# ${title} 兼容层运行配置
HOYO_GAME="${game}"
HOYO_REGION="${REGION}"
HOYO_BACKEND="${BACKEND}"
HOYO_METAL_HUD="${METAL_HUD}"
HOYO_METALFX="${METALFX}"
HOYO_MSYNC="${MSYNC}"
HOYO_RETINA="${RETINA}"
HOYO_EXTRA_ARGS=""
EOF
  fi

  if [ ! -f "$prefix/system.reg" ]; then
    [ -n "$TEMPLATE_PREFIX" ] || init_template_prefix
    info "正在秒级克隆【${title}】独立 Wine 容器……"
    rm -rf "$prefix"
    /bin/cp -c -R "$TEMPLATE_PREFIX" "$prefix" 2>/dev/null || /usr/bin/ditto "$TEMPLATE_PREFIX" "$prefix"
  else
    mkdir -p "$prefix/drive_c" "$prefix/dosdevices"
    info "正在更新【${title}】独立 Wine 环境（Prefix）……"
    if [ -L "$prefix/dosdevices/c:" ]; then
      rm "$prefix/dosdevices/c:"
    elif [ -e "$prefix/dosdevices/c:" ]; then
      fail "${title} 的 Wine C: 映射位置存在实体目录"
    fi
    ln -s "../drive_c" "$prefix/dosdevices/c:"

    rm -f "$prefix/drive_c/HoYoGames" "$prefix/drive_c/HoYoPlay"
    ln -s "$DEST/Games" "$prefix/drive_c/HoYoGames"
    ln -s "$DEST/Launcher" "$prefix/drive_c/HoYoPlay"

    load_game_environment "$RUNTIME_NEW" "$prefix" "$profile_file"
    # 首次初始化时屏蔽交互式 Mono/Gecko 下载弹窗，保证全自动流畅配置
    WINEDLLOVERRIDES="${WINEDLLOVERRIDES};mscoree,mshtml=" \
      "$WINE_BIN" wineboot.exe -u >>"$detail_log" 2>&1
    "$WINE_ROOT/bin/wineserver" -w >>"$detail_log" 2>&1

    # 仅在独立开源运行库模式下配对 DXMT builtin PE 组件到 prefix/system32；
    # 切换到 CrossOver 引擎时清理旧 DXMT 副本，让 CrossOver 原生 D3DMetal (apple_gptk) 干净接管
    mkdir -p "$prefix/drive_c/windows/system32"
    if [ "$RUNTIME_SOURCE" != "crossover" ]; then
      for dll in d3d11.dll dxgi.dll d3d10core.dll winemetal.dll nvapi64.dll nvngx.dll; do
        if [ -f "$WINE_ROOT/lib/wine/x86_64-windows/$dll" ]; then
          rm -f "$prefix/drive_c/windows/system32/$dll"
          cp "$WINE_ROOT/lib/wine/x86_64-windows/$dll" "$prefix/drive_c/windows/system32/$dll"
        fi
      done
    else
      for dll in d3d11.dll dxgi.dll d3d10core.dll winemetal.dll nvapi64.dll nvngx.dll; do
        rm -f "$prefix/drive_c/windows/system32/$dll"
      done
    fi

    # 导入中文字体映射，防止启动器与游戏内弹窗中文方块乱码
    "$WINE_BIN" reg.exe import "$RUNTIME_NEW/fonts.reg" >>"$detail_log" 2>&1
    "$WINE_ROOT/bin/wineserver" -w >>"$detail_log" 2>&1
  fi

  # 转为可搬动相对路径（整夹拷到外置盘或改名后无需重装！）
  rm -f "$prefix/drive_c/HoYoGames" "$prefix/drive_c/HoYoPlay" "$prefix/dosdevices/c:"
  ln -s "../../../../Games" "$prefix/drive_c/HoYoGames"
  ln -s "../../../../Launcher" "$prefix/drive_c/HoYoPlay"
  ln -s "../drive_c" "$prefix/dosdevices/c:"

  # 确保不遗留指向临时事务目录的悬挂符号链接
  while IFS= read -r -d '' link; do
    case "$(readlink "$link")" in
      "$work"/*) fail "${title} 环境中残留临时目录链接：$link" ;;
    esac
  done < <(/usr/bin/find "$state_dir" -type l -print0)

  printf '%s\n' "$VERSION" > "$state_dir/installed-version"
done

assert_idle
wine_started=0
detail_log=""

printf '%s\n' "$final_games" > "$work/new/State/enabled-games"
printf '%s\n' "$VERSION" > "$work/new/State/installed-version"

stage="部署运行脚本与独立快捷应用"
for script in run.sh common.sh diagnose.sh cleanup.sh uninstall.sh test-installation.sh; do
  cp "$RES/$script" "$work/new/$script"
  chmod 755 "$work/new/$script"
done
if [ -f "$manifest" ]; then
  cp "$manifest" "$work/new/payload-manifest.tsv"
else
  printf 'format\t1\nversion\t%s\nmode\tonline\n' "$VERSION" > "$work/new/payload-manifest.tsv"
fi

[ ! -d "$DEST/Apps" ] || /usr/bin/ditto "$DEST/Apps" "$work/new/Apps"

create_shortcut_app() {
  local app_title="$1" launch_mode="$2" bundle_id="$3"
  local app="$work/new/Apps/${app_title}.app"
  if [ -e "$app" ] || [ -L "$app" ]; then
    [ -d "$app" ] && [ ! -L "$app" ] || fail "已有同名快捷入口不是文件夹，不会覆盖：${app_title}.app"
    local existing_id
    existing_id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist" 2>/dev/null || true)"
    case "$existing_id" in
      com.hoyocompat.installed.*) ;;
      *) fail "已有同名应用不属于本安装器，不会覆盖：${app_title}.app" ;;
    esac
  fi
  rm -rf "$app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  if [ -n "$LOCK_BIN" ]; then
    cp "$LOCK_BIN" "$app/Contents/MacOS/HoYoCompatLauncher"
  else
    cat >"$app/Contents/MacOS/HoYoCompatLauncher" <<'SH'
#!/bin/bash
set -euo pipefail
APP_DIR="$(cd "$(dirname "$0")/../.." && pwd -P)"
ROOT="$(cd "$APP_DIR/../.." && pwd -P)"
MODE="$(/usr/libexec/PlistBuddy -c 'Print :LaunchMode' "$APP_DIR/Contents/Info.plist")"
if [ "${1:-}" = "--check" ]; then
  echo "${MODE}: ${ROOT}"
  exit 0
fi
if [ "$MODE" = "Diagnose" ]; then
  exec /bin/bash "$ROOT/diagnose.sh"
else
  exec /bin/bash "$ROOT/run.sh" "$MODE"
fi
SH
  fi
  chmod 755 "$app/Contents/MacOS/HoYoCompatLauncher"
  [ ! -f "$RES/AppIcon.icns" ] || cp "$RES/AppIcon.icns" "$app/Contents/Resources/AppIcon.icns"

  local plist="$app/Contents/Info.plist"
  /usr/bin/plutil -create xml1 "$plist"
  /usr/bin/plutil -insert CFBundleExecutable -string HoYoCompatLauncher "$plist"
  /usr/bin/plutil -insert CFBundleIdentifier -string "$bundle_id" "$plist"
  /usr/bin/plutil -insert CFBundleName -string "$app_title" "$plist"
  /usr/bin/plutil -insert CFBundleDisplayName -string "$app_title" "$plist"
  /usr/bin/plutil -insert CFBundleIconFile -string AppIcon "$plist"
  /usr/bin/plutil -insert CFBundlePackageType -string APPL "$plist"
  /usr/bin/plutil -insert CFBundleShortVersionString -string "${VERSION}" "$plist"
  /usr/bin/plutil -insert LSMinimumSystemVersion -string 14.0 "$plist"
  /usr/bin/plutil -insert InstallRoot -string "$DEST" "$plist"
  /usr/bin/plutil -insert LaunchMode -string "$launch_mode" "$plist"
  /usr/bin/codesign --force --sign - --timestamp=none "$app" >/dev/null 2>&1
  /usr/bin/codesign --verify --strict "$app" >/dev/null 2>&1
}

create_shortcut_app "米哈游启动器" "Launcher" "com.hoyocompat.installed.Launcher"
create_shortcut_app "米游兼容诊断" "Diagnose" "com.hoyocompat.installed.Diagnose"
for game in "${FINAL_GAMES_LIST[@]}"; do
  title="$(game_display_name "$game")"
  lmode="$(game_launch_mode "$game")"
  create_shortcut_app "$title" "$lmode" "com.hoyocompat.installed.${lmode}"
done

assert_idle
stage="原子切换到新版本环境"
for name in Runtime State Apps Launcher run.sh common.sh diagnose.sh cleanup.sh uninstall.sh test-installation.sh payload-manifest.tsv; do
  [ -e "$work/new/$name" ] || continue
  if [ -e "$DEST/$name" ]; then
    mv "$DEST/$name" "$work/backup/$name"
  fi
  touched+=("$name")
  mv "$work/new/$name" "$DEST/$name"
done

stage="核验最终安装完整性"
verify_installation "$DEST"
committed=1
info "环境 ${VERSION} 已完成原子切换与核验，正在自动清理旧版本备份……"
