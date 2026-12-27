#!/bin/bash
# HoYo Wine 安全自动清理脚本
# 仅在安装/升级成功提交且 Wine 完全退出后执行；绝不跟随符号链接，绝不删除实体游戏数据。
set -uo pipefail

ROOT="${1:?请提供安装根目录}"
problem=0
removed=0
reclaimed_kb=0

warn_c() { printf '清理提醒：%s\n' "$*" >&2; }
stop_c() { warn_c "$*"; exit 1; }

[[ "$ROOT" = /* && "$ROOT" != / && "$ROOT" != *$'\n'* && "$ROOT" != *$'\r'* && "$ROOT" != *$'\t'* ]] || stop_c "安装目录无效，未清理"
[ -d "$ROOT" ] && [ ! -L "$ROOT" ] || stop_c "安装目录不是实体文件夹，未清理"
ROOT="$(cd "$ROOT" && pwd -P)" || exit 1

for item in .hoyo-compat-v1 payload-manifest.tsv common.sh Runtime/.payload-id State/enabled-games; do
  [ -f "$ROOT/$item" ] && [ ! -L "$ROOT/$item" ] || stop_c "缺少已安装版本标记：${item}，未清理"
done
for item in Runtime State; do
  [ -d "$ROOT/$item" ] && [ ! -L "$ROOT/$item" ] || stop_c "当前运行环境目录异常：${item}，未清理"
done

# shellcheck disable=SC1091
source "$ROOT/common.sh"
fail() { stop_c "$*"; }
assert_idle
printf '▸ 正在清理旧版本运行库备份与过期日志……\n'

safe_path() {
  local path="$1" parent
  case "$path" in
    "$ROOT"/*) ;;
    *) warn_c "路径超出安装根目录，保留：$path"; return 1 ;;
  esac
  parent="$path"
  while [ "$parent" != "$ROOT" ]; do
    if [ -L "$parent" ]; then
      warn_c "检测到符号链接，保留并不访问其目标：${parent#"$ROOT"/}"
      return 1
    fi
    parent="$(dirname "$parent")"
  done
}

# 检测旧备份目录中是否混入了实体游戏文件；符号链接不跟随
safe_content() {
  local path="$1" game devices own_device
  safe_path "$path" || return 1
  [ -d "$path" ] || return 0
  if ! game="$(/usr/bin/find -P -x "$path" \( \
      \( -type f \( -iname 'YuanShen.exe' -o -iname 'GenshinImpact.exe' -o -iname 'StarRail.exe' -o -iname 'ZenlessZoneZero.exe' -o -iname 'BH3.exe' -o -iname 'PetitPlanet.exe' \) \) -o \
      \( -type d \( -iname 'YuanShen_Data' -o -iname 'GenshinImpact_Data' -o -iname 'StarRail_Data' -o -iname 'ZenlessZoneZero_Data' -o -iname 'BH3_Data' -o -iname 'PetitPlanet_Data' \) \) \
    \) -print 2>&1)"; then
    warn_c "无法扫描目录，保守保留：${path#"$ROOT"/}（$game）"
    problem=1
    return 1
  fi
  [ -z "$game" ] || { warn_c "发现实体米游游戏文件，整体保留：${path#"$ROOT"/}"; return 1; }
  own_device="$(/usr/bin/stat -f %d "$path")" || { problem=1; return 1; }
  devices="$(/usr/bin/find -P -x "$path" -type d -exec /usr/bin/stat -f %d {} + | /usr/bin/sort -u)" || {
    warn_c "无法校验挂载点边界，保守保留：${path#"$ROOT"/}"
    problem=1
    return 1
  }
  [ "$devices" = "$own_device" ] || { warn_c "目录跨磁盘挂载点，保守保留：${path#"$ROOT"/}"; return 1; }
}

remove_owned() {
  local path="$1" size
  [ -e "$path" ] || [ -L "$path" ] || return 0
  safe_content "$path" || return 0
  size="$(/usr/bin/du -sk "$path" | /usr/bin/awk '{print $1}')" || { warn_c "无法计算大小，保留：${path#"$ROOT"/}"; problem=1; return 0; }
  if /bin/rm -rf "$path"; then
    removed=$((removed + 1))
    reclaimed_kb=$((reclaimed_kb + size))
    printf '  · 已清理：%s\n' "${path#"$ROOT"/}"
  else
    warn_c "删除失败，保留：${path#"$ROOT"/}"
    problem=1
  fi
}

finish_directory() {
  local path="$1"
  [ -d "$path" ] && [ ! -L "$path" ] || return 0
  if [ -z "$(/bin/ls -A "$path")" ]; then
    /bin/rmdir "$path" || { warn_c "无法移除空目录：${path#"$ROOT"/}"; problem=1; }
  else
    warn_c "保留未识别的自定义内容或受保护文件：${path#"$ROOT"/}"
  fi
}

valid_payload_id() {
  [ -f "$1/.payload-id" ] && [ ! -L "$1/.payload-id" ] || return 1
  /usr/bin/awk 'NF==2 && $1~/^[A-Za-z0-9][A-Za-z0-9._-]*$/ && $2~/^[0-9a-f]+$/ && length($2)==64 {good++} END{exit NR!=1 || good!=1}' "$1/.payload-id"
}

owned_backup() {
  local path="$1"
  [ -f "$path/.hoyo-backup-v1" ] && [ ! -L "$path/.hoyo-backup-v1" ] && [ ! -s "$path/.hoyo-backup-v1" ]
}

clean_backup_runtime() {
  local path="$1"
  [ -d "$path" ] || [ -L "$path" ] || return 0
  safe_path "$path" || return 0
  valid_payload_id "$path" || { warn_c "无法识别旧运行库归属，保留：${path#"$ROOT"/}"; return 0; }
  remove_owned "$path/runtime"
  for item in environment.sh CORE-SHA256.txt PROFILE-SHA256.txt RUNTIME-SHA256.txt fonts.reg version.json licenses protonextras jadeite hoyowine-startup-helper external-engine.path .payload-id .DS_Store; do
    remove_owned "$path/$item"
  done
  finish_directory "$path"
}

clean_backup_state() {
  local path="$1" sub name
  [ -d "$path" ] || [ -L "$path" ] || return 0
  safe_content "$path" || return 0
  for sub in "$path"/*; do
    [ -d "$sub" ] && [ ! -L "$sub" ] || continue
    name="$(basename "$sub")"
    case "$name" in
      genshin|starrail|zzz|bh3|petitplanet|custom-*)
        safe_content "$sub" || continue
        for item in prefix profile.env installed-version .DS_Store; do
          remove_owned "$sub/$item"
        done
        finish_directory "$sub"
        ;;
    esac
  done
  for item in enabled-games installed-version custom-games.tsv geek-overrides.env .DS_Store; do
    remove_owned "$path/$item"
  done
  finish_directory "$path"
}

clean_backup_apps() {
  local path="$1" app plist id
  [ -d "$path" ] || [ -L "$path" ] || return 0
  safe_path "$path" || return 0
  for app in "$path"/*.app; do
    [ -d "$app" ] && [ ! -L "$app" ] || continue
    plist="$app/Contents/Info.plist"
    [ -f "$plist" ] && [ ! -L "$plist" ] || continue
    safe_path "$plist" || continue
    id="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist" 2>/dev/null || true)"
    case "$id" in
      com.hoyocompat.installed.*) remove_owned "$app" ;;
    esac
  done
  remove_owned "$path/.DS_Store"
  finish_directory "$path"
}

clean_backup_launcher() {
  local path="$1"
  [ -d "$path" ] || [ -L "$path" ] || return 0
  safe_content "$path" || return 0
  finish_directory "$path/Installers"
  # 仅当新目录已具备官方启动器或旧备份目录为空时清理，绝不误删用户自有文件
  if [ -z "$(/bin/ls -A "$path")" ]; then
    finish_directory "$path"
  elif [ -f "$path/.official-version" ] && [ ! -L "$path/.official-version" ]; then
    remove_owned "$path"
  else
    finish_directory "$path"
  fi
}

if [ -d "$ROOT/.runtime-backups" ] || [ -L "$ROOT/.runtime-backups" ]; then
  if safe_path "$ROOT/.runtime-backups"; then
    for backup in "$ROOT/.runtime-backups/"*; do
      [ -e "$backup" ] || [ -L "$backup" ] || continue
      safe_path "$backup" || continue
      name="$(basename "$backup")"
      if [[ "$name" =~ ^[0-9]{8}-[0-9]{6}-[0-9]+$ ]] && owned_backup "$backup"; then
        clean_backup_runtime "$backup/Runtime"
        clean_backup_state "$backup/State"
        clean_backup_apps "$backup/Apps"
        clean_backup_launcher "$backup/Launcher"
        for item in run.sh common.sh diagnose.sh cleanup.sh uninstall.sh test-installation.sh payload-manifest.tsv .DS_Store; do
          remove_owned "$backup/$item"
        done
        remaining="$(/usr/bin/find -P "$backup" -mindepth 1 -maxdepth 1 ! -name .hoyo-backup-v1 -print)" || { problem=1; continue; }
        if [ -z "$remaining" ]; then
          remove_owned "$backup/.hoyo-backup-v1"
        fi
        finish_directory "$backup"
      else
        warn_c "保留未识别的备份目录：${backup#"$ROOT"/}"
      fi
    done
    remove_owned "$ROOT/.runtime-backups/.DS_Store"
    finish_directory "$ROOT/.runtime-backups"
  fi
fi

for leftover in "$ROOT/.setup-work."*; do
  [ -e "$leftover" ] || [ -L "$leftover" ] || continue
  warn_c "保留之前中断的安装临时现场：${leftover#"$ROOT"/}"
done

printf '✓ 清理完成：已移除 %s 项旧内容（释放约 %s MiB）；当前运行环境、游戏本体与官方启动器完整保留。\n' "$removed" "$((reclaimed_kb / 1024))"
exit "$problem"
