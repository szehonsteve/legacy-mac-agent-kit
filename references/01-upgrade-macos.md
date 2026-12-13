# 无 U 盘升级 macOS：完整流程

> 所有命令中的 `<MODEL>`、`<DISK>`、`<VERSION>` 请按你的实际值替换。
> 本仓库不含任何真实设备标识、内网地址或凭据。

## 0. 开始前

```bash
# 确认机型标识符
sysctl -n hw.model
# 例：MacBookPro12,1

# 确认内存与磁盘
sysctl -n hw.memsize          # 字节，至少 4GB，建议 8GB+
df -h /                       # 至少 32GB 可用

# 确认 OpenCore 挂载状态（应无 SD 卡等外置 EFI 干扰）
diskutil list
```

**必做**：完整备份。本流程是覆盖安装，数据通常保留，但系统级操作没有绝对安全。

## 1. 安装 OCLP

从 [GitHub Releases](https://github.com/dortania/OpenCore-Legacy-Patcher/releases) 下载最新稳定版 pkg，双击安装。

**不要**手工解包取 app —— 那样会漏掉 privileged-helper 的 setuid 位，后面必然报 `SET_UID_MISSING`。详见 `05-pitfalls.md` 坑 1。

验证安装：

```bash
defaults read "/Library/Application Support/Dortania/OpenCore-Patcher.app/Contents/Info" CFBundleShortVersionString
```

## 2. 构建 OpenCore 并写到内置 EFI

```bash
sudo "/Applications/OpenCore-Patcher.app/Contents/MacOS/OpenCore-Patcher" \
  --build \
  --model <MODEL> \
  --disk /dev/disk0
```

关键点：

- `--model` 必须是 `sysctl -n hw.model` 的输出，一个字符都不能错
- `/dev/disk0` 是内置物理盘，EFI 分区通常是 `disk0s1`（209.7 MB）
- 如果 `diskutil list` 显示内置盘不是 disk0，改成实际值

GUI 方式更直观：`Build and Install OpenCore` → `Install OpenCore` → 选内置盘 → 选 EFI 分区。看到 `OpenCore has been installed` 才算成功。

## 3. 重启验证引导（关键，不要跳过）

```bash
sudo reboot
```

重启时按住 **Option (⌥)** 不放，直到出现启动选择界面：

1. 应能看到 **`EFI Boot`**
2. 选它 → OpenCore 菜单出现
3. 选你的原系统卷 → 能正常进桌面

**进不去就停**。回到步骤 2 检查机型，不要带着未验证的引导往下装系统。

## 4. 让目标机自己下载安装器

```bash
# 看看有哪些版本可下
softwareupdate --list-full-installers | grep -i sequoia

# 下载指定版本（不需要 sudo）
softwareupdate --fetch-full-installer --full-installer-version <VERSION>
```

看到 `Successfully installed` 或 `Installer is at /Applications/Install macOS Sequoia.app` 就成。

**为什么不让别的机器下载再拷过来**：手工搬运安装器会破坏签名资源封条，`startosinstall` 报 `installer is damaged`。目标机自己下，格式一定对。详见 `05-pitfalls.md` 坑 2。

验证安装器：

```bash
pkgutil --check-signature "/Applications/Install macOS Sequoia.app" | head -3
codesign -dv --verbose=4 "/Applications/Install macOS Sequoia.app" 2>&1 | grep -E "CodeDirectory|hashes"
```

## 5. 运行 GUI 安装器

打开 `/Applications/Install macOS Sequoia.app`，走向导：

1. `Continue` → `Agree`（软件许可）
2. 选目标盘（**内置盘**，不要选安装器盘）→ `Continue`
3. `Install` → 输密码
4. 自动重启，进入安装流程

**不要用** `startosinstall --eraseinstall`：它要求签名封条完全有效，且会抹掉数据。GUI 覆盖安装更宽容，数据保留。

安装过程 40–70 分钟，会重启 2–4 次。每次重启按住 Option → EFI Boot → 选安装器继续。

## 6. 首次进桌面：立刻打 Root Patch

装完第一次进桌面，界面可能白屏或极卡。这是显卡无加速，**不是故障**。

```bash
open -a /Applications/OpenCore-Patcher.app
```

点 `Post-Install Root Patch` → `Start Root Patching` → 输密码 → 完成后重启。

系统可能弹 `System Extension Updated` 要求授权系统扩展。OCLP 官方提示可以忽略，重启即生效。

验证：

```bash
system_profiler SPDisplaysDataType | grep -E "Chipset Model|VRAM|Metal"
```

正常输出应包含 `Metal Support: Metal 2`。如果 Metal 缺失 → Root Patch 没生效，重跑一次。

## 7. 验收清单

| 项 | 验证方式 |
|---|---|
| 图形加速 | `system_profiler` 有 Metal 支持；启动台动画流畅 |
| 亮度键 | F1/F2 改变屏幕亮度 |
| Wi-Fi | 能扫到并连接网络 |
| 蓝牙 | 能发现设备 |
| 音频 | 内置扬声器出声 |
| 摄像头 | FaceTime 预览有画面 |
| 睡眠 | 合盖再开能唤醒 |

任一项不过 → 重跑 Root Patch 再验。
