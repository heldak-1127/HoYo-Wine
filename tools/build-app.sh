#!/bin/bash
# =============================================================================
#  构建自包含的「HoYo Wine.app」（开源 Wine + DXMT 米哈游 Mac 兼容层）
#
#  用法：
#    bash tools/build-app.sh [输出目录] [版本号] [可选: 离线 Runtime payload 目录] [可选: 官方启动器 EXE]
#  示例：
#    bash tools/build-app.sh ./dist v1.0.0
#    bash tools/build-app.sh ./dist v1.0.0 ./payload
#    bash tools/build-app.sh ./dist v1.0.0 ./payload ~/Desktop/ZenlessZoneZero_setup_202610281529.exe
# =============================================================================
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
OUTPUT="${1:-$REPO/dist}"
VERSION="${2:-Beta-3}"
PAYLOAD_DIR="${3:-}"
OFFICIAL_EXE="${4:-}"
BUILD_NUM="3"

[[ "$VERSION" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || { echo "✗ 版本号格式无效：$VERSION" >&2; exit 2; }

mkdir -p "$OUTPUT"
OUTPUT="$(cd "$OUTPUT" && pwd -P)"
FINAL_APP="$OUTPUT/HoYo Wine.app"
FINAL_ZIP="$OUTPUT/HoYo-Wine-${VERSION#v}.zip"

SWIFTC="$(xcrun --find swiftc 2>/dev/null || command -v swiftc || true)"
SDK="$(xcrun --show-sdk-path 2>/dev/null || true)"
[ -n "$SWIFTC" ] || { echo "✗ 需要 Xcode Command Line Tools（swiftc）才能构建原生 App" >&2; exit 1; }

echo "▸ 校验全部 Shell 脚本语法"
for s in common.sh setup.sh run.sh cleanup.sh diagnose.sh uninstall.sh test-installation.sh; do
  bash -n "$REPO/scripts/$s"
done

STAGE="$(mktemp -d "$OUTPUT/.hoyo-build.XXXXXX")"
cleanup() { [ -n "${STAGE:-}" ] && [ -d "$STAGE" ] && rm -rf "$STAGE"; }
trap cleanup EXIT

APP="$STAGE/HoYo Wine.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/licenses"

echo "▸ 编译原生 Swift AppKit 二进制（arm64，macOS 14.0+）"
SWIFT_FLAGS=(-O -swift-version 5 -target arm64-apple-macos14.0 -framework AppKit -framework Combine -framework QuartzCore -framework WebKit)
[ -z "$SDK" ] || SWIFT_FLAGS+=(-sdk "$SDK")
"$SWIFTC" "${SWIFT_FLAGS[@]}" \
  "$REPO/gui/HoYoModel.swift" "$REPO/gui/HoYoAppKitMain.swift" \
  -o "$APP/Contents/MacOS/HoYoCompatLauncher"
chmod 755 "$APP/Contents/MacOS/HoYoCompatLauncher"

if [ -f "$REPO/tools/startup-helper.c" ]; then
  echo "▸ 编译并校验星铁 /etc/hosts 15 秒启动辅助程序"
  if [ -f "$REPO/tools/startup-helper-test.c" ]; then
    xcrun clang -Wall -Wextra -Werror "$REPO/tools/startup-helper-test.c" -o "$STAGE/startup-helper-test"
    "$STAGE/startup-helper-test"
  fi
  xcrun clang -Wall -Wextra -Werror -arch arm64 -mmacosx-version-min=14.0 \
    "$REPO/tools/startup-helper.c" -o "$APP/Contents/Resources/hoyowine-startup-helper"
  chmod 755 "$APP/Contents/Resources/hoyowine-startup-helper"
  /usr/bin/codesign --force --sign - --timestamp=none "$APP/Contents/Resources/hoyowine-startup-helper"
  /usr/bin/codesign --verify --strict "$APP/Contents/Resources/hoyowine-startup-helper"
fi

if [ -d "$REPO/jadeite" ]; then
  echo "▸ 校验并内置 Jadeite 4.1.0 组件"
  mkdir -p "$APP/Contents/Resources/jadeite"
  verify_and_copy_jadeite() {
    local name="$1" expected_size="$2" expected_sha="$3"
    local src="$REPO/jadeite/$name" dst="$APP/Contents/Resources/jadeite/$name"
    [ -f "$src" ] || { echo "✗ 缺少 Jadeite 组件：$src" >&2; exit 1; }
    [ "$(/usr/bin/stat -f '%z' "$src")" = "$expected_size" ] || { echo "✗ Jadeite 组件大小不匹配：$name" >&2; exit 1; }
    [ "$(/usr/bin/shasum -a 256 "$src" | /usr/bin/awk '{print $1}')" = "$expected_sha" ] || { echo "✗ Jadeite 组件 SHA-256 校验失败：$name" >&2; exit 1; }
    cp -p "$src" "$dst"
  }
  verify_and_copy_jadeite "jadeite.exe" "44544" "b784e84924ff6e62050bf0d41272cd54a9e71881f77d4bfc8fe1fc52ed81eed9"
  verify_and_copy_jadeite "game_payload.dll" "36352" "08dc4aff0008aa3752e58a7d922986906f7e39c34cc6b52b44394ac5cf9e1fd9"
  verify_and_copy_jadeite "launcher_payload.dll" "17408" "165d7efbf854367ff06c4a2404687680765e0f5ca3acb13de84e7c4b018f65ff"
  [ ! -f "$REPO/jadeite/LICENSE.txt" ] || cp -p "$REPO/jadeite/LICENSE.txt" "$APP/Contents/Resources/jadeite/LICENSE.txt"
fi

echo "▸ 写入 Info.plist（${VERSION} / build ${BUILD_NUM}）"
sed -e "s/@INSTALLER_VERSION@/${VERSION}/g" -e "s/@BUILD@/${BUILD_NUM}/g" \
  "$REPO/gui/Info.plist.in" > "$APP/Contents/Info.plist"
/usr/bin/plutil -lint "$APP/Contents/Info.plist" >/dev/null

echo "▸ 复制核心脚本、字体配置、图标与开源协议"
for s in common.sh setup.sh run.sh cleanup.sh diagnose.sh uninstall.sh test-installation.sh; do
  cp -p "$REPO/scripts/$s" "$APP/Contents/Resources/$s"
  chmod 755 "$APP/Contents/Resources/$s"
done
cp -p "$REPO/scripts/fonts.reg" "$APP/Contents/Resources/fonts.reg"
[ ! -f "$REPO/gui/AppIcon.icns" ] || cp -p "$REPO/gui/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
[ ! -f "$REPO/gui/rail-logo.gif" ] || cp -p "$REPO/gui/rail-logo.gif" "$APP/Contents/Resources/rail-logo.gif"
[ ! -d "$REPO/gui/game-icons" ] || /usr/bin/ditto "$REPO/gui/game-icons" "$APP/Contents/Resources/game-icons"
[ ! -d "$REPO/licenses" ] || /usr/bin/ditto "$REPO/licenses" "$APP/Contents/Resources/licenses"
[ ! -f "$REPO/dev-notes.md" ] || cp -p "$REPO/dev-notes.md" "$APP/Contents/Resources/dev-notes.md"

echo "▸ 内置自包含维护源码（gui / scripts / tools / patches / tests / jadeite）"
mkdir -p "$APP/Contents/Resources/source"
for src_dir in gui scripts tools patches tests licenses jadeite; do
  [ ! -d "$REPO/$src_dir" ] || /usr/bin/ditto "$REPO/$src_dir" "$APP/Contents/Resources/source/$src_dir"
done
[ ! -f "$REPO/dev-notes.md" ] || cp -p "$REPO/dev-notes.md" "$APP/Contents/Resources/source/dev-notes.md"

if [ -d "$REPO/protonextras" ]; then
  /usr/bin/ditto "$REPO/protonextras" "$APP/Contents/Resources/protonextras"
fi
if [ -f "$REPO/patches/ws2_32-prefer-ipv4.so" ]; then
  cp -p "$REPO/patches/ws2_32-prefer-ipv4.so" "$APP/Contents/Resources/ws2_32-prefer-ipv4.so"
  chmod 755 "$APP/Contents/Resources/ws2_32-prefer-ipv4.so"
  /usr/bin/codesign --force --sign - --timestamp=none "$APP/Contents/Resources/ws2_32-prefer-ipv4.so"
fi

if [ -n "$PAYLOAD_DIR" ]; then
  PAYLOAD_DIR="$(cd "$PAYLOAD_DIR" && pwd -P)"
  ARCHIVE_NAME="Wine_HoYo-Runtime-${VERSION}.tar.xz"
  ARCHIVE_SRC="$PAYLOAD_DIR/$ARCHIVE_NAME"
  [ -f "$ARCHIVE_SRC" ] || { echo "✗ 缺少离线运行库归档：$ARCHIVE_SRC" >&2; exit 1; }
  echo "▸ 校验并内嵌离线运行库归档：$ARCHIVE_NAME"
  python3 - "$ARCHIVE_SRC" <<'PY'
import pathlib, posixpath, sys, tarfile
allowed = {'runtime', 'licenses', 'protonextras', 'jadeite', 'hoyowine-startup-helper', 'environment.sh', 'RUNTIME-SHA256.txt', 'CORE-SHA256.txt',
           'PROFILE-SHA256.txt', 'fonts.reg', 'version.json'}
with tarfile.open(sys.argv[1], 'r:xz') as archive:
    names = set()
    for entry in archive.getmembers():
        p = pathlib.PurePosixPath(entry.name)
        assert not p.is_absolute() and '..' not in p.parts, entry.name
        assert p.parts and p.parts[0] == 'Runtime', entry.name
        assert len(p.parts) == 1 or p.parts[1] in allowed, entry.name
        if entry.issym() or entry.islnk():
            assert not posixpath.isabs(entry.linkname), entry.name
            target = posixpath.normpath(posixpath.join(posixpath.dirname(entry.name), entry.linkname)
                                        if entry.issym() else entry.linkname)
            assert target.startswith('Runtime/'), (entry.name, entry.linkname)
        assert entry.name not in names, entry.name
        names.add(entry.name)
    for req in ('Runtime/environment.sh', 'Runtime/CORE-SHA256.txt', 'Runtime/PROFILE-SHA256.txt', 'Runtime/fonts.reg'):
        assert req in names, f'Missing {req}'
print(f'Offline Runtime verified: {len(names)} entries')
PY
  cp "$ARCHIVE_SRC" "$APP/Contents/Resources/$ARCHIVE_NAME"
  ARCHIVE_HASH="$(/usr/bin/shasum -a 256 "$APP/Contents/Resources/$ARCHIVE_NAME" | /usr/bin/awk '{print $1}')"
  printf 'format\t1\nversion\t%s\npayload\tRuntime\t%s\t%s\n' "$VERSION" "$ARCHIVE_NAME" "$ARCHIVE_HASH" \
    > "$APP/Contents/Resources/payload-manifest.tsv"
fi

if [ -n "$OFFICIAL_EXE" ]; then
  [ -f "$OFFICIAL_EXE" ] || { echo "✗ 指定的官方启动器安装包不存在：$OFFICIAL_EXE" >&2; exit 1; }
  echo "▸ 原样内嵌官方米哈游启动器安装包（不修改任何字节）：$(basename "$OFFICIAL_EXE")"
  mkdir -p "$APP/Contents/Resources/official-launcher"
  cp -p "$OFFICIAL_EXE" "$APP/Contents/Resources/official-launcher/$(basename "$OFFICIAL_EXE")"
fi

find "$APP" -name '.DS_Store' -type f -delete 2>/dev/null || true

echo "▸ ad-hoc 签名并严格校验"
/usr/bin/xattr -cr "$APP" 2>/dev/null || true
/usr/bin/codesign --force --sign - --timestamp=none "$APP"
/usr/bin/codesign --verify --strict "$APP"

echo "▸ 生成分发 ZIP 与 SHA256SUMS.txt"
COPYFILE_DISABLE=1 /usr/bin/ditto -c -k --norsrc --noextattr --noqtn --noacl --keepParent "$APP" "$STAGE/installer.zip"
/usr/bin/unzip -tq "$STAGE/installer.zip" >/dev/null

rm -rf "$FINAL_APP" "$FINAL_ZIP"
mv "$APP" "$FINAL_APP"
mv "$STAGE/installer.zip" "$FINAL_ZIP"
(cd "$OUTPUT" && /usr/bin/shasum -a 256 "$(basename "$FINAL_ZIP")" > SHA256SUMS.txt)

echo "✓ 构建成功："
echo "  App: $FINAL_APP"
echo "  ZIP: $FINAL_ZIP"
