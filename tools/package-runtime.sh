#!/bin/bash
# 将本地已验证的开源 Wine + DXMT 打包为离线可复用归档（Wine_HoYo-Runtime-<ver>.tar.xz）
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
WINE_TAR="${1:?请提供 Gcenx wine-devel-*.tar.xz 路径}"
DXMT_TAR="${2:?请提供 3Shain dxmt-*-builtin.tar.gz 路径}"
OUT_DIR="${3:?请提供输出目录}"
VERSION="${4:-v1.0.0}"
WINEMAC_SO="${5:-}"
WS2_32_SO="${6:-}"
PROTON_EXTRAS_DIR="${7:-}"
JADEITE_DIR="${8:-}"

[[ "$VERSION" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || { echo "✗ 版本号无效：$VERSION" >&2; exit 2; }
mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd -P)"
TARGET="$OUT_DIR/Wine_HoYo-Runtime-${VERSION}.tar.xz"
[ ! -e "$TARGET" ] || { echo "✗ 目标文件已存在，拒绝覆盖：$TARGET" >&2; exit 1; }

# shellcheck disable=SC1091
source "$REPO/scripts/common.sh"

STAGE="$(mktemp -d "${TMPDIR:-/tmp}/hoyo-runtime-pkg.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
RUNTIME="$STAGE/Runtime"
mkdir -p "$RUNTIME/runtime" "$RUNTIME/licenses"

echo "▸ 解压开源 Wine：$WINE_TAR"
/usr/bin/tar -xf "$WINE_TAR" -C "$RUNTIME/runtime"
WINE_ROOT="$(resolve_wine_root "$RUNTIME/runtime")" || fail "Wine 压缩包结构不支持"

echo "▸ 合并开源 DXMT：$DXMT_TAR"
mkdir -p "$STAGE/dxmt"
/usr/bin/tar -xf "$DXMT_TAR" -C "$STAGE/dxmt"
dxmt_win="$(/usr/bin/find "$STAGE/dxmt" -type d -name 'x86_64-windows' -print -quit)"
dxmt_win32="$(/usr/bin/find "$STAGE/dxmt" -type d -name 'i386-windows' -print -quit)"
dxmt_unix="$(/usr/bin/find "$STAGE/dxmt" -type d -name 'x86_64-unix' -print -quit)"
[ -n "$dxmt_win" ] || fail "DXMT 包缺少 x86_64-windows"
mkdir -p "$WINE_ROOT/lib/wine/x86_64-windows" "$WINE_ROOT/lib/wine/i386-windows" "$WINE_ROOT/lib/wine/x86_64-unix"
for dll in d3d11.dll dxgi.dll d3d10core.dll winemetal.dll nvngx.dll; do
  [ ! -f "$dxmt_win/$dll" ] || cp -f "$dxmt_win/$dll" "$WINE_ROOT/lib/wine/x86_64-windows/$dll"
done
if [ -n "$dxmt_win32" ]; then
  for dll in d3d11.dll dxgi.dll d3d10core.dll winemetal.dll; do
    [ ! -f "$dxmt_win32/$dll" ] || cp -f "$dxmt_win32/$dll" "$WINE_ROOT/lib/wine/i386-windows/$dll"
  done
fi
[ -z "$dxmt_unix" ] || [ ! -f "$dxmt_unix/winemetal.so" ] || cp -f "$dxmt_unix/winemetal.so" "$WINE_ROOT/lib/wine/x86_64-unix/winemetal.so"

WINEMAC_BRIDGE="false"
if [ -n "$WINEMAC_SO" ]; then
  [ -f "$WINEMAC_SO" ] || fail "指定的 winemac.so 不存在：$WINEMAC_SO"
  if ! /usr/bin/nm -gU "$WINEMAC_SO" 2>/dev/null | /usr/bin/grep -q '_macdrv_functions'; then
    fail "指定的 winemac.so 缺少 DXMT 所需的 _macdrv_functions 导出符号：$WINEMAC_SO"
  fi
  echo "▸ 合并带 DXMT Metal 桥接符号的开源 winemac.so：$WINEMAC_SO"
  cp -f "$WINEMAC_SO" "$WINE_ROOT/lib/wine/x86_64-unix/winemac.so"
  /usr/bin/codesign --force --sign - "$WINE_ROOT/lib/wine/x86_64-unix/winemac.so" >/dev/null 2>&1 || true
  WINEMAC_BRIDGE="true"
fi

WS2_PREFER_IPV4="false"
if [ -n "$WS2_32_SO" ]; then
  [ -f "$WS2_32_SO" ] || fail "指定的 ws2_32.so 不存在：$WS2_32_SO"
  if ! /usr/bin/strings "$WS2_32_SO" 2>/dev/null | /usr/bin/grep -q 'WINE_PREFER_IPV4'; then
    fail "指定的 ws2_32.so 不包含 WINE_PREFER_IPV4 支持：$WS2_32_SO"
  fi
  echo "▸ 合并支持 IPv4 优先下载加速的开源 ws2_32.so：$WS2_32_SO"
  cp -f "$WS2_32_SO" "$WINE_ROOT/lib/wine/x86_64-unix/ws2_32.so"
  /usr/bin/codesign --force --sign - "$WINE_ROOT/lib/wine/x86_64-unix/ws2_32.so" >/dev/null 2>&1 || true
  WS2_PREFER_IPV4="true"
fi

PROTON_STEAM_BRIDGE="false"
if [ -n "$PROTON_EXTRAS_DIR" ]; then
  [ -d "$PROTON_EXTRAS_DIR" ] || fail "指定的 Proton Steam 组件目录不存在：$PROTON_EXTRAS_DIR"
  mkdir -p "$RUNTIME/protonextras"
  for f in steam64.exe steam32.exe lsteamclient64.dll lsteamclient32.dll; do
    [ -f "$PROTON_EXTRAS_DIR/$f" ] || fail "缺少 Proton Steam 兼容组件：$PROTON_EXTRAS_DIR/$f"
    cp -f "$PROTON_EXTRAS_DIR/$f" "$RUNTIME/protonextras/$f"
  done
  echo "▸ 合并开源 Valve Proton Steam 兼容入口组件：$PROTON_EXTRAS_DIR"
  PROTON_STEAM_BRIDGE="true"
fi

JADEITE_BRIDGE="false"
if [ -n "$JADEITE_DIR" ]; then
  [ -d "$JADEITE_DIR" ] || fail "指定的 Jadeite 组件目录不存在：$JADEITE_DIR"
  mkdir -p "$RUNTIME/jadeite"
  for f in jadeite.exe game_payload.dll launcher_payload.dll; do
    [ -f "$JADEITE_DIR/$f" ] || fail "缺少 Jadeite 组件：$JADEITE_DIR/$f"
    cp -f "$JADEITE_DIR/$f" "$RUNTIME/jadeite/$f"
  done
  [ ! -f "$JADEITE_DIR/LICENSE.txt" ] || cp -f "$JADEITE_DIR/LICENSE.txt" "$RUNTIME/jadeite/LICENSE.txt"
  echo "▸ 合并 Jadeite 4.1.0 兼容入口组件：$JADEITE_DIR"
  JADEITE_BRIDGE="true"
fi

cp "$REPO/scripts/fonts.reg" "$RUNTIME/fonts.reg"
[ ! -d "$REPO/licenses" ] || /usr/bin/ditto "$REPO/licenses" "$RUNTIME/licenses"
cat >"$RUNTIME/environment.sh" <<'EOF'
#!/bin/bash
export WINEARCH=win64
export WINEMSYNC=1
export WINE_PREFER_IPV4=1
export WINEDEBUG=-all,err+all
export MTL_DEBUG_LAYER=0
export MTL_SHADER_VALIDATION=0
EOF
chmod 755 "$RUNTIME/environment.sh"
cat >"$RUNTIME/version.json" <<EOF
{
  "version": "${VERSION}",
  "wine_source": "$(basename "$WINE_TAR")",
  "dxmt_source": "$(basename "$DXMT_TAR")",
  "winemac_dxmt_bridge": ${WINEMAC_BRIDGE},
  "ws2_32_prefer_ipv4": ${WS2_PREFER_IPV4},
  "proton_steam_bridge": ${PROTON_STEAM_BRIDGE},
  "jadeite_bridge": ${JADEITE_BRIDGE},
  "created_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF

python3 - "$RUNTIME" "$WINE_ROOT" <<'PY'
import hashlib, pathlib, sys
runtime_root = pathlib.Path(sys.argv[1])
wine_root = pathlib.Path(sys.argv[2])
def sha256(p: pathlib.Path) -> str:
    h = hashlib.sha256()
    with p.open('rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()
rt = runtime_root / 'runtime'
(runtime_root / 'RUNTIME-SHA256.txt').write_text(''.join(
    f'{sha256(p)}  ./{p.relative_to(rt).as_posix()}\n'
    for p in sorted(rt.rglob('*')) if p.is_file() and not p.is_symlink()))
core = ['bin/wine', 'bin/wineserver',
        'lib/wine/x86_64-windows/d3d11.dll', 'lib/wine/x86_64-windows/dxgi.dll',
        'lib/wine/x86_64-windows/winemetal.dll', 'lib/wine/x86_64-unix/winemetal.so',
        'lib/wine/x86_64-unix/winemac.so', 'lib/wine/x86_64-unix/ws2_32.so']
(runtime_root / 'CORE-SHA256.txt').write_text(''.join(
    f'{sha256(wine_root / rel)}  ./{rel}\n' for rel in core if (wine_root / rel).is_file()))
(runtime_root / 'PROFILE-SHA256.txt').write_text(''.join(
    f'{sha256(runtime_root / f)}  ./{f}\n' for f in ('environment.sh', 'fonts.reg', 'version.json', 'CORE-SHA256.txt')))
PY

COPYFILE_DISABLE=1 /usr/bin/tar -c -J --no-xattrs --no-acls --no-mac-metadata -f "$STAGE/out.tar.xz" -C "$STAGE" Runtime
mv "$STAGE/out.tar.xz" "$TARGET"
(cd "$OUT_DIR" && /usr/bin/shasum -a 256 "$(basename "$TARGET")" > "$(basename "$TARGET").sha256")
echo "✓ 已生成离线运行库：$TARGET"
