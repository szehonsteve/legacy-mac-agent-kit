---
name: legacy-mac-agent-kit
description: >
  把官方已停止支持的 Intel Mac 升级到最新 macOS，并改造成可被 AI agent 远程控制的设备。
  覆盖 OCLP 无 U 盘升级、Root Patch 恢复显卡加速、CrossDesk 双端部署、MCP 授权、
  三通道备份架构与故障切换。已实测机型 MacBookPro12,1（2015 款 13 英寸）。
  触发词：老 Mac 升级、旧 MacBook 升级 macOS、OCLP、OpenCore Legacy Patcher、白屏、
  installer is damaged、SET_UID_MISSING、CrossDesk 部署、agent 远控、老 Mac 改 agent 设备。
agent_created: true
---

# 老 Mac 升级 + Agent 远控

把 2015 年左右的 Intel Mac 从"官方停止支持"状态，改造成能跑最新 macOS 且可被 AI agent 完全控制的设备。

## 什么时候用这个 skill

- 用户想把一台老 MacBook / iMac 升到超出官方支持范围的 macOS 版本
- 用户遇到 OCLP 安装报错：`FileNotFoundError: privileged-helper`、`SET_UID_MISSING`、`installer is damaged`
- 用户升级后出现白屏、界面卡顿、光标一顿一顿
- 用户想把老 Mac 变成 agent 可远程操作的设备（截图/点击/输入/传文件）
- 用户需要一套不会因单点故障而失联的远控架构

## 决策树：先判断能不能做

```
1. 拿机型标识符
   sysctl -n hw.model

2. 查 OCLP 官方支持表
   https://dortania.github.io/OpenCore-Legacy-Patcher/MODELS.html
   ├─ 在表内且无 Legacy Metal 警告 → 可做，走本 skill 流程
   ├─ 在表内但有 Legacy Metal 警告 → 可做，但图形补丁更复杂，需额外验证
   └─ 不在表内 → 不可做，停止

3. 查内存与磁盘
   ├─ 内存 < 4GB → Sequoia 起不来（要求 3GB+，实测建议 8GB 以上）
   └─ 可用磁盘 < 32GB → 装不下

4. 查目标 macOS 版本的 OCLP 适配状态
   OCLP release notes 是否声明支持该版本
```

## 执行流程（四阶段）

### 阶段 1：升级 macOS

核心原则：**不要手工搬安装器**。

```bash
# 1) 装 OCLP（走官方 pkg，不要手工解包，见 references/05-pitfalls.md 坑 1）
# 2) 写 OpenCore 到内置 EFI
sudo "/Applications/OpenCore-Patcher.app/Contents/MacOS/OpenCore-Patcher" \
  --build --model <机型标识符> --disk /dev/disk0

# 3) 重启验证 OpenCore 能引导（按住 Option → EFI Boot → 原系统）
#    这一步进不去就停下，别往下走

# 4) 让目标机自己下安装器
softwareupdate --fetch-full-installer --full-installer-version <版本号>

# 5) 运行 GUI 安装器覆盖安装（不要用 startosinstall --eraseinstall）
```

完整命令、预期输出、失败判断 → `references/01-upgrade-macos.md`

### 阶段 2：恢复显卡加速（必做）

装完系统第一次进桌面，界面会卡、可能白屏。这不是坏了。

```bash
open -a /Applications/OpenCore-Patcher.app
# 点 Post-Install Root Patch → Start Root Patching → 输密码 → 重启
```

验证成功的标志：

```bash
system_profiler SPDisplaysDataType | grep -E "Chipset Model|VRAM|Metal"
# 应输出类似：Intel Iris Graphics 6100 / 1536 MB / Metal 2
```

如果 `Metal Support` 缺失或 VRAM 异常 → Root Patch 没生效，重跑。

### 阶段 3：部署远控通道

```bash
# 被控端装 CrossDesk x64（Intel Mac 必须 x64，不是 arm64）
# 包地址见 references/02-remote-control-setup.md
sudo installer -pkg crossdesk-macos-x64-<版本>.pkg -target /
```

MCP 授权是**一次性**的，选错要重来：

1. `crossdesk_open` 弹出浏览器授权面板
2. 填被控端 ID 和密码
3. **授权范围必须选「允许 Agent 操作」**（选「仅查看画面」则永久只能看不能动）
4. 勾「保存设备」+「允许下次自动连接」→ 以后免面板直连

### 阶段 4：配置备份通道

至少配两条独立通道。推荐组合：

| 通道 | 协议 | 用途 |
|---|---|---|
| CrossDesk MCP | 云端信号 + 自建传输 | agent 自动化 |
| SSH | 局域网 22 端口 | 运维抢修、跑脚本 |
| DuoDesk / 其他 | 点对点 | 人工远控 |

详见 `references/03-three-channel-backup.md`

## 关键判断依据（别信错的信号）

| 你以为的判断 | 实际正确的判断 |
|---|---|
| `crossdesk_get_session` 返回 `state: ready` 说明连着 | ❌ 进程死后它仍报 ready。要看**截图能否成功** |
| 系统设置里 Accessibility 开关是蓝的就生效了 | ❌ app 内仍显示 "Open settings"。要关掉再开 + ⌘Q 重启 app |
| `killall <app>` 能停掉进程 | ❌ CrossDesk 忽略 SIGTERM。必须 `kill -9` |
| 授权后可以升级权限 | ❌ observe-only 会话无法升级，只能重授权 |

## 参考文件

| 文件 | 内容 |
|---|---|
| `references/01-upgrade-macos.md` | 升级全流程，含每步预期输出 |
| `references/02-remote-control-setup.md` | CrossDesk 双端部署 + MCP 授权细节 |
| `references/03-three-channel-backup.md` | 三通道架构、故障矩阵、切换决策树 |
| `references/04-troubleshooting.md` | 按症状索引的故障速查 |
| `references/05-pitfalls.md` | 踩过的所有坑，含根因分析 |

## 硬性约束

- Root Patch 之后**不要动 SIP**，会破坏补丁
- 大版本 OTA 前先确认 OCLP 已适配该版本
- 任何系统级操作前先备份
- 手工解包安装的 app 会缺 privileged-helper 的 setuid 位，必须 `chmod +s`
