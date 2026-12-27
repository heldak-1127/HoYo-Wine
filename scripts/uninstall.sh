#!/bin/bash
# HoYo Wine 安全卸载脚本
# 默认仅移除兼容层运行库、快捷应用与脚本；完整保留 Games/ 游戏本体和官方启动器。
set -euo pipefail

DEST=""
PURGE_STATE=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --dest) DEST="${2:?缺少 --dest 参数}"; shift 2 ;;
    --purge-state) PURGE_STATE=1; shift ;;
    *) echo "✗ 未知参数：$1" >&2; exit 2 ;;
  esac
done

[ -n "$DEST" ] || { echo "✗ 请提供安装目录（--dest）" >&2; exit 2; }
[ -d "$DEST" ] && [ ! -L "$DEST" ] || { echo "✗ 安装目录不存在或是符号链接" >&2; exit 1; }
DEST="$(cd "$DEST" && pwd -P)"
[ -f "$DEST/.hoyo-compat-v1" ] && [ ! -L "$DEST/.hoyo-compat-v1" ] || {
  echo "✗ 目标目录不是受本安装器管理的目录，已拒绝卸载以保护个人文件" >&2
  exit 1
}

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd -P)"
# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"
assert_idle

info "正在卸载 HoYo Wine 运行库与快捷方式……"
for item in Runtime Apps run.sh common.sh diagnose.sh cleanup.sh uninstall.sh test-installation.sh payload-manifest.tsv .runtime-backups .session.lock; do
  if [ -e "$DEST/$item" ] && [ ! -L "$DEST/$item" ]; then
    rm -rf "$DEST/$item"
    printf '  · 已移除：%s\n' "$item"
  fi
done

if [ "$PURGE_STATE" = 1 ]; then
  if [ -d "$DEST/State" ] && [ ! -L "$DEST/State" ]; then
    rm -rf "$DEST/State"
    printf '  · 已移除：State（独立 Wine Prefix 与设置缓存）\n'
  fi
  if [ -d "$DEST/Cache" ] && [ ! -L "$DEST/Cache" ]; then
    rm -rf "$DEST/Cache"
    printf '  · 已移除：Cache（下载缓存）\n'
  fi
else
  info "已保留 State/（Wine 配置与存档缓存）和 Cache/"
fi

rm -f "$DEST/.hoyo-compat-v1"
ok "卸载完成。Games/ 游戏本体与 Launcher/ 官方启动器均已完整保留。"
