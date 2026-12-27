#!/bin/bash
# HoYo Wine 只读隐私脱敏诊断包生成器
# 绝不启动 Wine，不读取账号或登录令牌文件，所有路径/用户名/凭据字段均脱敏。
set -euo pipefail
umask 077

case "$#" in
  0) requested_root="$(dirname "$0")" ;;
  2) [ "$1" = "--root" ] || { echo "用法：diagnose.sh [--root 安装目录]" >&2; exit 2; }; requested_root="$2" ;;
  *) echo "用法：diagnose.sh [--root 安装目录]" >&2; exit 2 ;;
esac

[ -d "$requested_root" ] && [ ! -L "$requested_root" ] || { echo "✗ 安装目录不存在或是符号链接" >&2; exit 1; }
INSTALL_ROOT_LOGICAL="$(cd "$requested_root" && pwd -L)"
INSTALL_ROOT="$(cd "$requested_root" && pwd -P)"
[ -f "$INSTALL_ROOT/.hoyo-compat-v1" ] && [ ! -L "$INSTALL_ROOT/.hoyo-compat-v1" ] || {
  echo "✗ 这不是受 HoYo Wine 管理的安装目录" >&2
  exit 1
}
[ ! -L "$INSTALL_ROOT/logs" ] || { echo "✗ 日志目录不能是符号链接" >&2; exit 1; }
mkdir -p "$INSTALL_ROOT/logs"

# shellcheck disable=SC1091
source "$INSTALL_ROOT/common.sh"

stamp="$(date +%Y%m%d-%H%M%S)"
name="support-${stamp}-$$"
work="$INSTALL_ROOT/logs/$name"
zip="$INSTALL_ROOT/logs/$name.zip"
[ ! -e "$work" ] && [ ! -e "$zip" ] || { echo "✗ 诊断包名称冲突，请重试" >&2; exit 1; }
mkdir -m 700 "$work"
completed=0
cleanup() {
  rm -rf "$work"
  [ "$completed" = 1 ] || rm -f "$zip"
}
trap cleanup EXIT

sanitize() {
  /usr/bin/awk -v root="$INSTALL_ROOT" -v logical_root="$INSTALL_ROOT_LOGICAL" -v home="${HOME:-}" '
    function replace_fixed(text, from, to,    at, out) {
      if (from == "") return text
      out = ""
      while ((at = index(text, from)) != 0) {
        out = out substr(text, 1, at - 1) to
        text = substr(text, at + length(from))
      }
      return out text
    }
    function redact_secrets(text,    lower, keys, count, i, at, first) {
      keys[++count] = "token=";          keys[++count] = "token:"
      keys[++count] = "\"token\"";      keys[++count] = " token "
      keys[++count] = "authorization=";  keys[++count] = "authorization:"
      keys[++count] = "cookie=";         keys[++count] = "cookie:"
      keys[++count] = "set-cookie";      keys[++count] = "password="
      keys[++count] = "password:";       keys[++count] = "passwd="
      keys[++count] = "secret=";         keys[++count] = "access_token"
      keys[++count] = "refresh_token";   keys[++count] = "sessionid="
      keys[++count] = "session_id=";     keys[++count] = "ltoken="
      keys[++count] = "stoken=";         keys[++count] = "combo_token"
      lower = tolower(text)
      first = 0
      for (i = 1; i <= count; ++i) {
        at = index(lower, keys[i])
        if (at && (!first || at < first)) first = at
      }
      if (first) return substr(text, 1, first - 1) "<SECRET_FIELDS_REDACTED>"
      return text
    }
    {
      line = replace_fixed($0, root, "<INSTALL_ROOT>")
      line = replace_fixed(line, logical_root, "<INSTALL_ROOT>")
      line = replace_fixed(line, home, "<HOME>")
      gsub(/\/Users\/[^\/[:space:]\"]+/, "<HOME>", line)
      gsub(/[Zz]:\\[Uu][Ss][Ee][Rr][Ss]\\[^\\[:space:]\"]+/, "<HOME>", line)
      gsub(/[Zz]:\/[Uu][Ss][Ee][Rr][Ss]\/[^\/[:space:]\"]+/, "<HOME>", line)
      gsub(/[Cc]:\\[Uu][Ss][Ee][Rr][Ss]\\[^\\[:space:]\"]+/, "<HOME>", line)
      gsub(/[Cc]:\/[Uu][Ss][Ee][Rr][Ss]\/[^\/[:space:]\"]+/, "<HOME>", line)
      print redact_secrets(line)
    }
  '
}

metadata_value() {
  local file="$1"
  if [ -f "$file" ] && [ ! -L "$file" ]; then
    /usr/bin/head -n 1 "$file"
  else
    printf '%s\n' unavailable
  fi
}

{
  printf 'bundle_format=1\n'
  printf 'created_local=%s\n' "$(date '+%Y-%m-%d %H:%M:%S %z')"
  printf 'macos_version=%s\n' "$(/usr/bin/sw_vers -productVersion 2>/dev/null || echo unavailable)"
  printf 'macos_build=%s\n' "$(/usr/bin/sw_vers -buildVersion 2>/dev/null || echo unavailable)"
  printf 'kernel_release=%s\n' "$(/usr/bin/uname -r 2>/dev/null || echo unavailable)"
  printf 'architecture=%s\n' "$(/usr/bin/uname -m 2>/dev/null || echo unavailable)"
  printf 'hardware_model=%s\n' "$(/usr/sbin/sysctl -n hw.model 2>/dev/null || echo unavailable)"
  printf 'cpu_brand=%s\n' "$(/usr/sbin/sysctl -n machdep.cpu.brand_string 2>/dev/null || echo unavailable)"
  printf 'memory_bytes=%s\n' "$(/usr/sbin/sysctl -n hw.memsize 2>/dev/null || echo unavailable)"
  printf 'logical_cpu=%s\n' "$(/usr/sbin/sysctl -n hw.logicalcpu 2>/dev/null || echo unavailable)"
  if /usr/bin/arch -x86_64 /usr/bin/true >/dev/null 2>&1; then
    printf 'rosetta_x86_64=yes\n'
  else
    printf 'rosetta_x86_64=no\n'
  fi
  printf 'filesystem=%s\n' "$(/usr/bin/stat -f %T "$INSTALL_ROOT" 2>/dev/null || echo unavailable)"
} | sanitize >"$work/system.txt"

{
  printf 'installed_version=%s\n' "$(metadata_value "$INSTALL_ROOT/State/installed-version")"
  printf 'enabled_games=%s\n' "$(metadata_value "$INSTALL_ROOT/State/enabled-games")"
  for game in genshin starrail zzz bh3 petitplanet; do
    if [ -f "$INSTALL_ROOT/State/$game/profile.env" ] && [ ! -L "$INSTALL_ROOT/State/$game/profile.env" ]; then
      printf '\n[%s]\n' "$game"
      cat "$INSTALL_ROOT/State/$game/profile.env"
    fi
  done
} | sanitize >"$work/installation.txt"

printf 'category\tsize\tsha256\tpath\n' >"$work/core-files.tsv"
record_file() {
  local category="$1" file="$2" relative size hash
  [ -f "$file" ] && [ ! -L "$file" ] || return 0
  relative="${file#"$INSTALL_ROOT"/}"
  case "$relative" in *$'\n'*|*$'\r'*|*$'\t'*) return 0;; esac
  size="$(/usr/bin/stat -f %z "$file")"
  hash="$(/usr/bin/shasum -a 256 "$file" | /usr/bin/awk '{print $1}')"
  printf '%s\t%s\t%s\t%s\n' "$category" "$size" "$hash" "$relative"
}

wine="$(resolve_wine_root "$INSTALL_ROOT/Runtime/runtime" 2>/dev/null || true)"
{
  if [ -n "$wine" ]; then
    record_file runtime "$wine/bin/wine"
    record_file runtime "$wine/bin/wineserver"
    for comp in d3d11.dll dxgi.dll winemetal.dll; do
      record_file runtime "$wine/lib/wine/x86_64-windows/$comp"
    done
    record_file runtime "$wine/lib/wine/x86_64-unix/winemetal.so"
  fi
  for comp in environment.sh CORE-SHA256.txt PROFILE-SHA256.txt RUNTIME-SHA256.txt version.json; do
    record_file runtime-profile "$INSTALL_ROOT/Runtime/$comp"
  done
  for game in genshin starrail zzz bh3 petitplanet; do
    exe="$(find_game_executable "$INSTALL_ROOT" "$game" || true)"
    [ -z "$exe" ] || record_file "game-${game}" "$exe"
    for comp in d3d11.dll dxgi.dll winemetal.dll; do
      record_file "prefix-${game}" "$INSTALL_ROOT/State/$game/prefix/drive_c/windows/system32/$comp"
    done
  done
  launcher_exe="$(find_hoyoplay_executable "$INSTALL_ROOT" || true)"
  [ -z "$launcher_exe" ] || record_file launcher "$launcher_exe"
} >>"$work/core-files.tsv"

sessions="$work/.sessions"
: >"$sessions"
for candidate in "$INSTALL_ROOT"/logs/session-*/run.log; do
  [ -f "$candidate" ] && [ ! -L "$candidate" ] || continue
  session_dir="$(dirname "$candidate")"
  [ -d "$session_dir" ] && [ ! -L "$session_dir" ] || continue
  case "$candidate" in *$'\n'*|*$'\r'*|*$'\t'*) continue;; esac
  mtime="$(/usr/bin/stat -f %m "$candidate" 2>/dev/null || echo 0)"
  printf '%020d\t%s\n' "$mtime" "$candidate" >>"$sessions"
done

session_count=0
while IFS=$'\t' read -r mtime candidate; do
  [ -n "$candidate" ] || continue
  session_count=$((session_count + 1))
  session_dir="$(dirname "$candidate")"
  result="$session_dir/result.json"
  {
    printf '=== session %d ===\n' "$session_count"
    printf 'source=%s\n' "$candidate"
    printf 'mtime_unix=%s\n' "$((10#$mtime))"
    if [ -f "$result" ] && [ ! -L "$result" ]; then
      cat "$result"
    fi
    /usr/bin/tail -n 30000 "$candidate" | /usr/bin/awk '
      {
        lower=tolower($0)
        if (lower ~ /(err:|fixme:d3d|dxmt|winemetal|metal|ntoskrnl|mhyprot|hoyokprotect|anticheat|crash|exception|unhandled|vulkan)/) print substr($0, 1, 2048)
      }
    ' | /usr/bin/tail -n 1000
  } | sanitize >>"$work/recent-errors.log"
done < <(LC_ALL=C /usr/bin/sort -r "$sessions" | /usr/bin/head -n 5)
rm -f "$sessions"
if [ "$session_count" -eq 0 ]; then
  printf '%s\n' 'No session run.log was found.' >"$work/recent-errors.log"
fi

cat >"$work/README.txt" <<'EOF'
HoYo Wine 只读脱敏诊断包

包含：系统与芯片摘要、安装与启用的游戏配置、开源 Wine / DXMT 核心文件与游戏主程序哈希、最近五次运行日志中的图形与错误摘要行。
不含：账号、登录凭证/Token/Cookie、完整 Wine Prefix、游戏资源本体或设备序列号。
所有安装路径、用户主目录、用户名及常见凭据字段均已自动替换为占位符。
EOF

/bin/chmod 600 "$work"/*
/usr/bin/ditto -c -k --norsrc --noextattr --noacl --keepParent "$work" "$zip"
/usr/bin/unzip -tq "$zip" >/dev/null
/bin/chmod 600 "$zip"
rm -rf "$work"
completed=1
trap - EXIT
printf 'DIAGNOSTIC_ZIP=%s\n' "$zip"
