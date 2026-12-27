#!/bin/bash
# HoYo Wine 只读完整性体检脚本（绝不启动 Wine 或修改文件）
set -euo pipefail

DEST="$(cd "${1:?请提供安装根目录}" && pwd -P)"
# shellcheck disable=SC1091
source "$DEST/common.sh"

test -f "$DEST/.hoyo-compat-v1"
test -f "$DEST/payload-manifest.tsv"
test -x "$DEST/run.sh"
test -x "$DEST/diagnose.sh"
test -x "$DEST/cleanup.sh"

/bin/bash "$DEST/run.sh" --check

enabled="$(/usr/bin/head -n 1 "$DEST/State/enabled-games")"
IFS=',' read -r -a games <<< "$enabled"

expected_apps=('米哈游启动器' '米游兼容诊断')
for game in "${games[@]}"; do
  folder="$(game_folder_name "$game")"
  prefix="$DEST/State/$game/prefix"
  test -d "$DEST/Games/$folder"
  test "$(readlink "$prefix/drive_c/HoYoGames")" = "../../../../Games"
  test "$(readlink "$prefix/drive_c/HoYoPlay")" = "../../../../Launcher"
  test "$(readlink "$prefix/dosdevices/c:")" = "../drive_c"
  expected_apps+=("$(game_display_name "$game")")
done

if [ -f "$DEST/Runtime/RUNTIME-SHA256.txt" ] && [ ! -f "$DEST/Runtime/external-engine.path" ]; then
  (cd "$DEST/Runtime/runtime" && /usr/bin/shasum -a 256 -c ../RUNTIME-SHA256.txt) >/dev/null
fi
(cd "$DEST/Runtime" && /usr/bin/shasum -a 256 -c PROFILE-SHA256.txt) >/dev/null

for name in "${expected_apps[@]}"; do
  app="$DEST/Apps/${name}.app"
  test -d "$app"
  /usr/bin/codesign --verify --strict "$app"
  "$app/Contents/MacOS/HoYoCompatLauncher" --check >/dev/null
done

ok "只读体检全部通过：运行库校验、多游戏相对映射与独立快捷应用签名均正常"
