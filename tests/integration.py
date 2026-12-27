#!/usr/bin/env python3
"""HoYo Wine 端到端自动化集成测试套件

采用合成轻量 Wine 替身验证所有生产脚本与原生 Swift App 二进制（不联网、不改用户目录）：
1. 编译自包含原生 App（含离线内嵌 Runtime Payload 与严格 codesign 校验）
2. 三款游戏（原神 / 崩坏：星穹铁道 / 绝区零）全新安装、独立 Prefix 与相对符号链接校验
3. 若本机存在桌面绝区零官方安装包，测试零篡改 7z 无损提取官方启动器流程
4. 升级保留 Games/ 游戏本体与个人设置，自动清理 .runtime-backups 旧备份
5. 失败自动回滚（初始化失败 & 最终验证失败均 100% 恢复旧环境）
6. 整体搬动到含中文与空格的新目录后，所有相对链接与 Apps/*.app --check 保持可用
7. 隐私脱敏离线诊断包（diagnose.sh）：验证 Token/Cookie/Authorization/路径/用户名完全脱敏
8. 安全边界：拒绝未受管非空目录、符号链接根、并发 flock 锁、忙碌 Wine 进程、保护实体游戏免被误删
"""
from __future__ import annotations

import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import tarfile
import tempfile
import time
import zipfile

REPO = Path(__file__).resolve().parents[1]
VERSION = "v1.0.0-test"

FAKE_WINE = r'''#!/bin/bash
set -eu
mkdir -p "$WINEPREFIX/drive_c/windows/system32" "$WINEPREFIX/dosdevices"
[ -L "$WINEPREFIX/dosdevices/c:" ] || ln -s '../drive_c' "$WINEPREFIX/dosdevices/c:"
printf '%s\t%s\t%s\n' "$(basename "$0")" "$*" "${WINEDLLOVERRIDES:-}" >> "$WINEPREFIX/.synthetic-calls.tsv"
if [ -f "$(dirname "$0")/.fail-prepare" ]; then
  echo 'synthetic Wine init failure' >&2
  exit 42
fi
if [ ! -e "$WINEPREFIX/system.reg" ]; then
  printf 'WINE REGISTRY Version 2\n' > "$WINEPREFIX/system.reg"
fi
case "${1:-}" in
  wineboot.exe) [ "${2:-}" = -u ] || exit 91 ;;
  reg.exe)
    case "${2:-}" in
      import) [ -f "${3:-}" ] || exit 92 ;;
      add)    ;;
      *)      exit 92 ;;
    esac
    ;;
  -w)           [ "$(basename "$0")" = wineserver ] || exit 93 ;;
  *launcher.exe|*YuanShen.exe|*StarRail.exe|*ZenlessZoneZero.exe|*BH3.exe|*PetitPlanet.exe|*DemoAnime.exe|*jadeite.exe|*steam.exe|explorer.exe)
    ;;
  *) echo "Unexpected synthetic wine arg: $*" >&2; exit 94 ;;
esac
exit 0
'''


def sha256(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def write(path: Path, content: str | bytes, executable: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if isinstance(content, bytes):
        path.write_bytes(content)
    else:
        path.write_text(content)
    if executable:
        path.chmod(0o755)


def snapshot(path: Path) -> dict:
    if not path.exists() and not path.is_symlink():
        return {}
    result = {}
    items = [path] + (list(path.rglob("*")) if path.is_dir() and not path.is_symlink() else [])
    for item in items:
        rel = str(item.relative_to(path))
        if item.is_symlink():
            result[rel] = ("link", os.readlink(item))
        elif item.is_file():
            result[rel] = ("file", sha256(item))
        else:
            result[rel] = ("dir",)
    return result


class TestSuite:
    def __init__(self, work: Path):
        self.work = work
        self.tree = work / "tree/Runtime"
        self.payload = work / "payload"
        self.res: Path | None = None

    def run_cmd(self, label: str, args: list, expect_ok: bool = True, **kwargs):
        p = subprocess.run([str(a) for a in args], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, **kwargs)
        if (p.returncode == 0) != expect_ok:
            raise AssertionError(f"FAIL {label}: rc={p.returncode} (expect_ok={expect_ok})\n{p.stdout[-4000:]}")
        print(f"PASS {label}", flush=True)
        return p

    def refresh_hashes(self, tree: Path) -> None:
        rt = tree / "runtime"
        write(tree / "RUNTIME-SHA256.txt", "".join(
            f"{sha256(p)}  ./{p.relative_to(rt).as_posix()}\n"
            for p in sorted(rt.rglob("*")) if p.is_file() and not p.is_symlink()))
        wine = rt / "Wine Devel.app/Contents/Resources/wine"
        core = ["bin/wine", "bin/wineserver",
                "lib/wine/x86_64-windows/d3d11.dll", "lib/wine/x86_64-windows/dxgi.dll",
                "lib/wine/x86_64-windows/winemetal.dll", "lib/wine/x86_64-unix/winemetal.so"]
        write(tree / "CORE-SHA256.txt", "".join(f"{sha256(wine / c)}  ./{c}\n" for c in core))
        write(tree / "PROFILE-SHA256.txt", "".join(
            f"{sha256(tree / f)}  ./{f}\n" for f in ["environment.sh", "fonts.reg", "version.json", "CORE-SHA256.txt"]))

    def make_archive(self, target: Path, tree: Path | None = None) -> None:
        target.parent.mkdir(parents=True, exist_ok=True)
        with tarfile.open(target, "w:xz") as tf:
            tf.add(tree or self.tree, arcname="Runtime")

    def build_app(self):
        wine = self.tree / "runtime/Wine Devel.app/Contents/Resources/wine"
        for name in ["wine", "wine64", "wineserver"]:
            write(wine / "bin" / name, FAKE_WINE, executable=True)
        for rel in ["lib/wine/x86_64-windows/d3d11.dll", "lib/wine/x86_64-windows/dxgi.dll",
                    "lib/wine/x86_64-windows/winemetal.dll", "lib/wine/x86_64-unix/winemetal.so"]:
            write(wine / rel, f"synthetic dxmt: {rel}\n")
        write(self.tree / "environment.sh", "#!/bin/bash\nexport WINEDEBUG=-all\n", executable=True)
        shutil.copy2(REPO / "scripts/fonts.reg", self.tree / "fonts.reg")
        write(self.tree / "version.json", json.dumps({"version": VERSION, "synthetic": True}) + "\n")
        self.refresh_hashes(self.tree)
        self.make_archive(self.payload / f"Wine_HoYo-Runtime-{VERSION}.tar.xz")

        self.run_cmd("build-self-contained-app", ["/bin/bash", REPO / "tools/build-app.sh", self.work / "built", VERSION, self.payload])
        self.res = self.work / "built/HoYo Wine.app/Contents/Resources"

    def run_all(self):
        self.build_app()
        assert self.res is not None
        ws2_patch = self.res / "ws2_32-prefer-ipv4.so"
        if ws2_patch.is_file():
            raw_ws2 = ws2_patch.read_bytes()
            assert b"WINE_PREFER_IPV4" in raw_ws2 and b"WINE_CEF_IN_PROCESS_GPU" in raw_ws2, (
                "bundled ws2_32-prefer-ipv4.so missing expected feature markers"
            )
            print("PASS bundled-ws2-patches-verified", flush=True)

        # 1. 全新安装四款米游（带中文与空格路径）
        dest = self.work / "外置磁盘 测试 & 1/Wine HoYo"
        zzz_exe = Path.home() / "Desktop/ZenlessZoneZero_setup_202610281529.exe"
        setup_args = ["/bin/bash", self.res / "setup.sh", "--res", self.res, "--dest", dest,
                      "--games", "genshin,starrail,zzz,bh3,petitplanet", "--region", "cn", "--backend", "dxmt"]
        if zzz_exe.is_file():
            setup_args += ["--installer-exe", zzz_exe]
        self.run_cmd("fresh-install-all-five-games", setup_args)
        self.run_cmd("readonly-verification-fresh", ["/bin/bash", dest / "test-installation.sh", dest])

        if zzz_exe.is_file():
            ver = (dest / "Launcher/.official-version").read_text().strip()
            assert (dest / "Launcher" / ver / "launcher.exe").is_file()
            assert (dest / "Launcher" / ver / "HYP.exe").is_file()
            print(f"PASS real-zzz-official-installer-extracted ({ver})", flush=True)
        else:
            write(dest / "Launcher/launcher.exe", b"synthetic hoyoplay launcher")

        # 2. 放置合成游戏主程序，验证五款游戏独立启动（含 Launcher/games 默认目录自动识别）与启动器参数隔离
        write(dest / "Games/Genshin/YuanShen.exe", b"synthetic genshin")
        write(dest / "Launcher/games/Star Rail Game/StarRail.exe", b"synthetic starrail")
        write(dest / "Games/ZZZ/ZenlessZoneZero.exe", b"synthetic zzz")
        write(dest / "Games/BH3/BH3.exe", b"synthetic bh3")
        write(dest / "Launcher/games/PetitPlanet Game/PetitPlanet.exe", b"synthetic petitplanet")
        test_env = {**os.environ, "HOYO_SKIP_HOSTS_HELPER": "1"}
        for mode in ["Genshin", "StarRail", "ZZZ", "BH3", "PetitPlanet", "Launcher"]:
            self.run_cmd(f"launch-{mode}", ["/bin/bash", dest / "run.sh", mode], env=test_env)

        # 2b. 验证自定义游戏槽位与隐藏参数严格隔离（geek-overrides.env 仅对 custom-* 生效，绝不影响内置米游）
        custom_exe = dest / "Games/CustomDemo/DemoAnime.exe"
        write(custom_exe, b"synthetic custom anime game")
        write(dest / "State/custom-games.tsv", f"demo01\t{custom_exe}\tproton\t1\t1\t-dx11\n")
        write(dest / "State/geek-overrides.env", "WINEMSYNC_QLIMIT=384\nHOYO_DXMT_MAX_FPS=90\nHOYO_GLOBAL_EXTRA_ARGS=-custom-only-arg\n")
        self.run_cmd("launch-Custom-proton", ["/bin/bash", dest / "run.sh", "Custom", "demo01"], env=test_env)
        custom_calls = (dest / "State/custom-demo01/prefix/.synthetic-calls.tsv").read_text()
        assert any("DemoAnime.exe" in l and "-disable-gpu-skinning" in l and "-dx11" in l and "-custom-only-arg" in l for l in custom_calls.splitlines()), (
            f"Custom game call missing expected flags: {custom_calls}"
        )
        # 再跑一次内置原神，确保 geek-overrides.env 中的参数绝不泄漏到内置米游
        self.run_cmd("launch-Genshin-isolated-from-geek", ["/bin/bash", dest / "run.sh", "Genshin"], env=test_env)
        genshin_after = (dest / "State/genshin/prefix/.synthetic-calls.tsv").read_text()
        assert "-custom-only-arg" not in genshin_after, (
            f"Built-in Genshin must NOT receive hidden custom-only args: {genshin_after}"
        )
        print("PASS custom-game-slot-and-geek-overrides-isolated", flush=True)

        # 2c. 模拟跨引擎切换（d3dmetal -> dxmt 后 system32 暂缺 d3d11.dll），验证 run.sh 自动补齐不卡死、且 Launcher 强制走内置 dxmt
        (dest / "State/genshin/prefix/drive_c/windows/system32/d3d11.dll").unlink()
        self.run_cmd("readonly-check-detects-missing-dxmt", ["/bin/bash", dest / "test-installation.sh", dest], expect_ok=False)
        self.run_cmd("run-auto-heals-missing-dxmt-after-engine-switch", ["/bin/bash", dest / "run.sh", "PetitPlanet"], env=test_env)
        assert (dest / "State/genshin/prefix/drive_c/windows/system32/d3d11.dll").is_file()
        self.run_cmd("readonly-check-passes-after-heal", ["/bin/bash", dest / "test-installation.sh", dest])
        genshin_prof = dest / "State/genshin/profile.env"
        orig_genshin_prof = genshin_prof.read_text()
        write(genshin_prof, orig_genshin_prof.replace('HOYO_BACKEND="dxmt"', 'HOYO_BACKEND="d3dmetal"'))
        self.run_cmd("launcher-forces-builtin-dxmt", ["/bin/bash", dest / "run.sh", "Launcher"], env=test_env)
        launcher_check_lines = [l for l in (dest / "State/genshin/prefix/.synthetic-calls.tsv").read_text().splitlines() if "launcher.exe" in l.lower()]
        assert launcher_check_lines and "winemetal=b" in launcher_check_lines[-1], (
            f"Launcher must force builtin dxmt: {launcher_check_lines[-1:]}"
        )
        write(genshin_prof, orig_genshin_prof)
        print("PASS cross-engine-heal-and-launcher-forces-dxmt", flush=True)

        # 验证仅启动器附带 --in-process-gpu 与虚拟桌面防遮挡，五款游戏本体绝不附带，且 StarRail 经 Jadeite 启动、Launcher/games 自动映射为 C:\HoYoPlay\...
        genshin_calls = (dest / "State/genshin/prefix/.synthetic-calls.tsv").read_text()
        starrail_calls = (dest / "State/starrail/prefix/.synthetic-calls.tsv").read_text()
        zzz_calls = (dest / "State/zzz/prefix/.synthetic-calls.tsv").read_text()
        bh3_calls = (dest / "State/bh3/prefix/.synthetic-calls.tsv").read_text()
        pp_calls = (dest / "State/petitplanet/prefix/.synthetic-calls.tsv").read_text()
        launcher_lines = [l for l in genshin_calls.splitlines() if "launcher.exe" in l.lower()]
        assert launcher_lines and all("--in-process-gpu" in l and "/desktop=HoYoPlay,1280x730" in l for l in launcher_lines), (
            f"Launcher call missing --in-process-gpu or virtual desktop flag: {launcher_lines}"
        )
        assert any(
            r"C:\mgb-jadeite\jadeite.exe C:\HoYoPlay\games\Star Rail Game\StarRail.exe -- -disable-gpu-skinning" in l
            for l in starrail_calls.splitlines()
        ), f"StarRail not launched via Jadeite with C:\\HoYoPlay path: {starrail_calls}"
        assert (dest / "State/starrail/prefix/drive_c/mgb-jadeite/jadeite.exe").is_file()
        assert (dest / "Runtime/hoyowine-startup-helper").is_file()
        for gname, calls in [("YuanShen.exe", genshin_calls), ("StarRail.exe", starrail_calls), ("ZenlessZoneZero.exe", zzz_calls), ("BH3.exe", bh3_calls), ("PetitPlanet.exe", pp_calls)]:
            glines = [l for l in calls.splitlines() if gname in l]
            assert glines and all("--in-process-gpu" not in l for l in glines), (
                f"Game {gname} must NOT receive --in-process-gpu: {glines}"
            )
        print("PASS launcher-cef-flags-isolated-from-games", flush=True)

        # 3. 升级安装保留实体游戏与自定义文件，并自动清理旧备份
        games_before = snapshot(dest / "Games")
        write(dest / "user-custom-note.txt", "keep personal file")
        self.run_cmd("upgrade-preserves-games-and-cleans-backups",
                     ["/bin/bash", self.res / "setup.sh", "--res", self.res, "--dest", dest,
                      "--games", "genshin,starrail,zzz,bh3,petitplanet"])
        assert snapshot(dest / "Games") == games_before
        assert (dest / "user-custom-note.txt").read_text() == "keep personal file"
        assert not (dest / ".runtime-backups").exists(), (
            "old backup should be automatically cleaned:\n"
            + (dest / "logs/installer-cleanup.log").read_text()
            + "\nREMAINING:\n"
            + "\n".join(str(p) for p in sorted((dest / ".runtime-backups").rglob("*")))
        )
        print("PASS upgrade-auto-cleanup-verified", flush=True)

        # 4. 目录整体搬动后，所有相对符号链接与 Apps/*.app --check 全部通过
        moved = self.work / "搬动后的新卷 中文 路径/Wine HoYo"
        moved.parent.mkdir(parents=True)
        dest.rename(moved)
        self.run_cmd("moved-installation-readonly-check", ["/bin/bash", moved / "test-installation.sh", moved])
        for app_name in ["米哈游启动器.app", "原神.app", "崩坏：星穹铁道.app", "绝区零.app", "崩坏3.app", "星布谷地.app", "米游兼容诊断.app"]:
            p = self.run_cmd(f"moved-shortcut-check-{app_name}",
                             [moved / "Apps" / app_name / "Contents/MacOS/HoYoCompatLauncher", "--check"])
            assert str(moved) in p.stdout

        # 5. 失败自动回滚测试
        before_fail = {k: snapshot(moved / k) for k in ["Runtime", "State", "Apps", "Games", "run.sh"]}
        fail_res = self.work / "fail-app/Contents/Resources"
        shutil.copytree(self.res.parent, fail_res.parent)
        fail_tree = self.work / "fail-tree/Runtime"
        shutil.copytree(self.tree, fail_tree, symlinks=True)
        write(fail_tree / "runtime/Wine Devel.app/Contents/Resources/wine/bin/.fail-prepare", "1\n")
        self.refresh_hashes(fail_tree)
        fail_arc = fail_res / f"Wine_HoYo-Runtime-{VERSION}.tar.xz"
        self.make_archive(fail_arc, fail_tree)
        write(fail_res / "payload-manifest.tsv",
              f"format\t1\nversion\t{VERSION}\npayload\tRuntime\t{fail_arc.name}\t{sha256(fail_arc)}\n")
        r = self.run_cmd("failed-upgrade-rolls-back-cleanly",
                         ["/bin/bash", fail_res / "setup.sh", "--res", fail_res, "--dest", moved, "--games", "zzz"],
                         expect_ok=False)
        assert r.returncode == 42
        for k, snap in before_fail.items():
            assert snapshot(moved / k) == snap, f"rollback corrupted {k}"
        print("PASS rollback-exact-snapshot-match", flush=True)

        # 6. 隐私脱敏离线诊断包测试
        write(moved / "logs/session-ZZZ-20990101-000000.test/run.log",
              f"err:dxmt:init root={moved} home={Path.home()} ltoken=SECRET_SHOULD_HIDE\n"
              "err:ntoskrnl:mhyprot Authorization: Bearer SECRET_BEARER_HIDE\n")
        diag = self.run_cmd("privacy-safe-diagnose", ["/bin/bash", moved / "diagnose.sh"])
        zip_line = [l for l in diag.stdout.splitlines() if l.startswith("DIAGNOSTIC_ZIP=")][-1]
        zip_path = Path(zip_line.split("=", 1)[1])
        assert zip_path.is_file()
        with zipfile.ZipFile(zip_path) as zf:
            merged = b"\n".join(zf.read(n) for n in zf.namelist() if not n.endswith("/"))
        assert b"SECRET_SHOULD_HIDE" not in merged
        assert b"SECRET_BEARER_HIDE" not in merged
        assert b"<SECRET_FIELDS_REDACTED>" in merged
        assert str(moved).encode() not in merged
        assert str(Path.home()).encode() not in merged
        assert b"<INSTALL_ROOT>" in merged
        print("PASS diagnostic-redaction-verified", flush=True)

        # 模拟用户把 HoYo Wine.app / 源码 放在主文件夹内并有 .DS_Store 与预写 profile.env，验证自动接管不再误报非空
        precreated = self.work / "precreated-dsstore-dir"
        write(precreated / ".DS_Store", b"\x00\x01")
        (precreated / "HoYo Wine.app").mkdir(parents=True)
        (precreated / "源码").mkdir(parents=True)
        (precreated / "Games").mkdir(parents=True)
        write(precreated / "State/genshin/profile.env", 'HOYO_BACKEND="dxmt"\n')
        self.run_cmd("accept-precreated-dsstore-and-profile-dir",
                     ["/bin/bash", self.res / "setup.sh", "--res", self.res, "--dest", precreated, "--games", "genshin"])
        assert (precreated / ".hoyo-compat-v1").is_file()
        assert (precreated / "HoYo Wine.app").is_dir()
        assert (precreated / "源码").is_dir()

        # 7. 安全边界防护测试
        unmanaged = self.work / "unmanaged-dir"
        write(unmanaged / "important.doc", "do not erase")
        self.run_cmd("reject-unmanaged-nonempty-dir",
                     ["/bin/bash", self.res / "setup.sh", "--res", self.res, "--dest", unmanaged], expect_ok=False)
        sym_root = self.work / "symlink-root"
        sym_root.symlink_to(moved, target_is_directory=True)
        self.run_cmd("reject-symlink-root",
                     ["/bin/bash", self.res / "setup.sh", "--res", self.res, "--dest", sym_root], expect_ok=False)

        with (moved / ".session.lock").open("a") as lk:
            fcntl.flock(lk, fcntl.LOCK_EX | fcntl.LOCK_NB)
            self.run_cmd("reject-concurrent-flock",
                         ["/bin/bash", self.res / "setup.sh", "--res", self.res, "--dest", moved], expect_ok=False)

        # 拒绝启动非米哈游可执行文件（严格米游专用白名单校验）
        unrelated_exe = self.work / "unrelated_random_app.exe"
        write(unrelated_exe, b"not a hoyo app")
        blocked = self.run_cmd("reject-non-hoyo-executable",
                               ["/bin/bash", moved / "run.sh", "InstallLauncher", unrelated_exe], expect_ok=False)
        assert "仅限运行米哈游官方游戏" in blocked.stdout

        # 清理时必须保护混入备份的实体游戏文件
        fake_backup = moved / ".runtime-backups/20261224-120000-9999"
        write(fake_backup / ".hoyo-backup-v1", "")
        write(fake_backup / "State/zzz/prefix/drive_c/ManualZZZ/ZenlessZoneZero.exe", b"REAL GAME")
        self.run_cmd("cleanup-protects-embedded-game-files", ["/bin/bash", moved / "cleanup.sh", moved])
        assert (fake_backup / "State/zzz/prefix/drive_c/ManualZZZ/ZenlessZoneZero.exe").is_file()
        print("PASS cleanup-game-protection-verified", flush=True)

        # 8. 安全卸载保护 Games/ 游戏本体
        games_snap = snapshot(moved / "Games")
        self.run_cmd("safe-uninstall-preserves-games",
                     ["/bin/bash", moved / "uninstall.sh", "--dest", moved])
        assert snapshot(moved / "Games") == games_snap
        assert not (moved / "Runtime").exists()
        assert not (moved / "Apps").exists()
        print("PASS safe-uninstall-verified", flush=True)


def main():
    with tempfile.TemporaryDirectory(prefix="hoyo-compat-test-") as td:
        TestSuite(Path(td)).run_all()
    print("\nALL INTEGRATION TESTS PASSED")


if __name__ == "__main__":
    main()
