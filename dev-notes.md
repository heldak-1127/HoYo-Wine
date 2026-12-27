# 开发与构建笔记

面向想自行编译、二次开发或调试 HoYo Wine（当前版本 `Beta-3`）的说明。

## 环境要求

- Apple Silicon（arm64）Mac，macOS 14.0+
- Xcode Command Line Tools（提供 `swiftc` 和 `clang`）

## 目录结构

- `gui/`：原生 AppKit 主界面与模型（`HoYoModel.swift`、`HoYoAppKitMain.swift`、`Info.plist.in`、图标资源）
- `scripts/`：安装、启动、清理、诊断、卸载与体检脚本（`setup.sh`、`run.sh`、`common.sh` 等）
- `tools/`：构建与打包脚本（`build-app.sh`、`package-runtime.sh`）以及星铁临时 hosts 辅助程序（`startup-helper.c`）
- `patches/`：Wine `ws2_32` / `winemac` 补丁源码与预编译 `ws2_32-prefer-ipv4.so`
- `jadeite/`：星穹铁道兼容入口组件（Jadeite 4.1.0，遵循 MIT）
- `tests/`：自动化集成测试（`integration.py`）
- `licenses/`：第三方开源协议文本

## 实现要点

- **单一可执行文件**：`HoYoCompatLauncher` 同时作为主界面、独立快捷 App（由 `Info.plist` 的 `LaunchMode` 区分）、会话锁包装器（`--with-lock`，含内置浏览器窗口焦点切换）和星铁 15 秒 hosts 辅助入口（`--activate-starrail-hosts`）。
- **前缀与路径**：每款游戏独立前缀（`State/<game>/prefix`），前缀内指向 `Games/`、`Launcher/` 的映射均为相对符号链接，整个安装目录可直接移动。首次安装多游戏时先建模板前缀再用 APFS `cp -c` 克隆。
- **后端切换**：默认使用内置 MSync Wine + DXMT，支持免重装切换至本机 `/Applications/CrossOver.app`（D3DMetal）。官方启动器（`Launcher`）固定走内置 Wine + DXMT。
- **游戏入口**：原神、绝区零、崩坏3、星布谷地通过 Proton `steam.exe` 启动；星穹铁道通过 Jadeite 4.1.0 + 15 秒临时 hosts 窗口启动。
- **ws2_32 补丁**：`patches/ws2_32-prefer-ipv4.so` 同时包含 IPv4 优先下载和 `ZFGameBrowser.exe` 同进程 GPU 修复（解决内置浏览器白屏，零修改游戏文件）。
- **边界约束**：不修改游戏本体文件，运行前强制 `unset DYLD_INSERT_LIBRARIES`；隐藏设置的 `State/geek-overrides.env` 仅对自定义游戏（`State/custom-*`）生效，不影响内置游戏。

## 上游依赖基线

| 组件 | 版本 / 来源 | SHA-256 |
| --- | --- | --- |
| Wine | `yaagl/anime-game-wine` `wine-crossover-11.0-1-osx64-signed.tar.xz` | `89fa7e90fb626523a90d5867a03c6be785d017176739c6320a3b86c7838c3a35` |
| DXMT | `3Shain/dxmt` `dxmt-v0.81.tar.gz` | `476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3` |
| Jadeite | 4.1.0（已内置于 `jadeite/`） | 见 `tools/build-app.sh` |

## 构建与打包

仅构建 App（首次运行时自动在线拉取 Wine / DXMT）：

```bash
bash tools/build-app.sh ./dist Beta-3
```

打离线完整包（先合并运行库，再嵌入 App）：

```bash
# 1. 打包离线运行库（protonextras 为可选目录）
bash tools/package-runtime.sh <wine.tar.xz> <dxmt.tar.gz> ./payload Beta-3 "" ./patches/ws2_32-prefer-ipv4.so ./protonextras ./jadeite

# 2. 构建自包含 App（最后一个参数可按需附加官方启动器安装包）
bash tools/build-app.sh ./dist Beta-3 ./payload [可选: 官方启动器.exe]
```

升级 Wine 或 DXMT 时，同步更新 `scripts/common.sh` 中的 `DEFAULT_WINE_*` / `DEFAULT_DXMT_*` 及上表哈希。

## 新增内置游戏

需要同步改动以下文件：

- `scripts/common.sh`：目录名、显示名、启动模式、游戏列表与可执行文件查找
- `scripts/run.sh`：启动分支、白名单与兼容入口
- `scripts/setup.sh`：默认启用列表与升级保留分支
- `scripts/cleanup.sh`、`scripts/diagnose.sh`：清理保护与诊断遍历
- `gui/HoYoModel.swift`、`gui/HoYoAppKitMain.swift`：模型枚举、主题配色与图标（`gui/game-icons/<id>.png`）

## 验证与测试

```bash
# 脚本语法检查
for s in scripts/*.sh tools/*.sh; do bash -n "$s"; done

# 应用签名校验
codesign --verify --strict --verbose=2 "dist/HoYo Wine.app"

# 集成测试（42 项）
python3 tests/integration.py

# 对已有安装目录做只读体检
bash "<安装目录>/test-installation.sh" "<安装目录>"
```
