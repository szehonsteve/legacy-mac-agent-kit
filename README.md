# legacy-mac-agent-kit

把一台官方已停止支持的 Intel Mac，升级到最新 macOS，并改造成 **可被 AI agent 远程控制**的设备。

不是理论推演。整套流程在 2015 款 MacBook Pro 13"（MacBookPro12,1，i5/16GB）上完整跑通：
从 macOS 12.7.6 升到 **15.8.3**，显卡加速恢复，agent 可截图/点击/输入/传文件，且配了三通道互为备份的远控架构。

```
原系统 macOS 12.7.6  →  OCLP 2.5.1  →  macOS 15.8.3  →  CrossDesk x64 + MCP  →  agent 可完全控制
```

---

## 这套东西解决什么问题

苹果官方支持矩阵说 2015 款 MacBook Pro 最高只能到 macOS 12。但实际能上 15，前提是用 OpenCore Legacy Patcher（OCLP）绕过机型限制，并**必须**打 Root Patch 装回显卡驱动。

升完之后还有第二道坎：想让它当 agent 的"手和眼"，需要一个支持 MCP 的远控通道。CrossDesk 官方支持 macOS 14+，所以升到 15 才解锁。而且它的 MCP 授权有几个一次性坑，选错就得从头再来。

这个仓库把两段路的**每一个坑**都记下来了，包括我们踩过的、浪费了几小时的。

---

## 适用机型

已在以下配置完整验证：

| 项 | 值 |
|---|---|
| 机型 | MacBookPro12,1（MacBook Pro Retina 13-inch, Early 2015） |
| CPU | Intel Core i5 双核 |
| 内存 | 16 GB |
| 显卡 | Intel Iris Graphics 6100（Broadwell） |
| 原系统 | macOS 12.7.6 |
| 目标系统 | macOS 15.8.3 (24H241) |
| 结果 | 显卡加速正常（Metal 2 / 1536MB VRAM），agent 完全控制可用 |

**其他机型的适配性**：查 [OCLP 官方支持表](https://dortania.github.io/OpenCore-Legacy-Patcher/MODELS.html) 确认你的机型标识符（`sysctl hw.model`）。有 Legacy Metal 警告的机型需要额外处理，本仓库未覆盖。

---

## 作为 Agent Skill 使用（跨平台）

这个仓库本身就是一个 Agent Skill。`SKILL.md` 用通用 frontmatter 格式，
WorkBuddy / Claude Code / Codex / OpenCode / Hermes / Qoder 都能直接加载。

一条命令安装到任意平台：

```bash
# WorkBuddy
git clone https://github.com/szehonsteve/legacy-mac-agent-kit.git ~/.workbuddy-ai/skills/legacy-mac-agent-kit

# Claude Code
git clone https://github.com/szehonsteve/legacy-mac-agent-kit.git ~/.claude/skills/legacy-mac-agent-kit

# Codex
git clone https://github.com/szehonsteve/legacy-mac-agent-kit.git ~/.codex/skills/legacy-mac-agent-kit
```

装完**新开一个会话**，用触发词（"老 Mac 升级"、"OCLP"、"白屏"、"CrossDesk 部署"）即可唤起。
七个平台的完整路径表、验证方法、更新/卸载、以及 skill 与 MCP 的分工，见
[`references/06-install-as-skill.md`](references/06-install-as-skill.md)。

> 区分一下：本 skill 给 agent **知识**（怎么做、有哪些坑）；CrossDesk MCP 给 agent **能力**（真的截图、点击、传文件）。两个独立装。

## 快速开始

### 前置条件

- 目标 Mac 能正常启动（升级过程是覆盖安装，不是从零刷机）
- 32 GB 以上可用磁盘空间
- 稳定网络（安装器约 14.6 GB）
- **重要**：先备份数据。虽然覆盖安装保留数据，但任何系统级操作都有风险

### 三条命令的概览

```bash
# 1. 装 OCLP 并写 OpenCore 到内置 EFI（详见 references/01-upgrade-macos.md）
sudo "/Applications/OpenCore-Patcher.app/Contents/MacOS/OpenCore-Patcher" \
  --build --model MacBookPro12,1 --disk /dev/disk0

# 2. 让目标机自己下安装器（不要在别的机器上下载再拷，见下方"坑 2"）
softwareupdate --fetch-full-installer --full-installer-version 15.8.3

# 3. 装完系统后，必跑 Root Patch 恢复显卡加速
open -a /Applications/OpenCore-Patcher.app   # 点 Post-Install Root Patch
```

详细步骤、每步的预期输出、失败时的判断依据，都在 `references/` 里。

---

## 目录结构

```
legacy-mac-agent-kit/
├── README.md                      ← 你在看的这份
├── SKILL.md                       ← Agent skill 定义（Claude Code / WorkBuddy / Codex 等可直接加载）
├── LICENSE
├── references/
│   ├── 01-upgrade-macos.md        ← 无 U 盘升级 macOS 15 全流程
│   ├── 02-remote-control-setup.md ← CrossDesk 双端部署 + MCP 授权
│   ├── 03-three-channel-backup.md ← 三通道备份架构与故障切换
│   ├── 04-troubleshooting.md      ← 故障速查表（按症状索引）
│   ├── 05-pitfalls.md             ← 我们踩过的所有坑（血泪清单）
│   └── 06-install-as-skill.md     ← 装到各平台的完整步骤（WorkBuddy/Claude/Codex/...）
└── scripts/
    ├── check-model.sh             ← 检查机型与 OCLP 支持状态
    ├── verify-installer.sh        ← 校验安装器完整性（签名 + 文件大小）
    ├── health-check.sh            ← 三通道健康检查
    └── restart-remote.sh          ← 远程重启被控端（含 SIGKILL 处理）
```

---

## 核心经验（不看文档也要知道的五条）

1. **Root Patch 必打，否则白屏**
   macOS 15 装完但没打 OCLP Root Patch 时，Intel 核显没有加速驱动。系统能启动、能登录，但一渲染复杂界面就整屏白。这不是硬件坏了，打完补丁立刻好。

2. **安装器必须让目标机自己下载**
   在 A 机器下载的 `InstallAssistant.pkg`，手工解包塞到 B 机器，签名封条会损坏（`CodeDirectory hashes` 从 13+3 掉到 4+3），`startosinstall` 直接报 "installer is damaged"。让目标机跑 `softwareupdate --fetch-full-installer` 自己下，格式一定对。

3. **OCLP 的 privileged-helper 必须带 setuid**
   如果你手工从 pkg 里解出 app 而不是走官方 installer，helper 文件权限会是 `755`，OCLP 报 `SET_UID_MISSING`。必须 `chmod +s`，权限显示 `rwsr-xr-x` 才对。

4. **MCP 授权范围不能事后升级**
   CrossDesk 的授权面板里，如果选了「仅查看画面」，会话的 `control_allowed` 就是 `false`，之后调 `set_control` 只会得到 `CONTROL_DENIED`。必须断开重授权，一次选对「允许 Agent 操作」。

5. **三通道要独立，别做成串联**
   MCP、SSH、人工远控（如 DuoDesk）走完全不同的协议栈。我们实测过：杀掉 DuoDesk 不影响 CrossDesk 和 SSH；杀掉 CrossDesk 不影响 SSH 和 DuoDesk。保持它们独立，单点故障就不致命。

---

## 为什么需要三通道

单通道远控的老问题是：**通道挂了，你就失去了修复它的手段**。

这是实测出来的故障矩阵：

| 故障场景 | MCP | SSH | DuoDesk | 能否恢复 |
|---|---|---|---|---|
| CrossDesk 崩溃 | ❌ | ✅ | ✅ | ✅ SSH 重启它 |
| DuoDesk 崩溃 | ✅ | ✅ | ❌ | ✅ 任一通道 |
| SSH 挂了 | ✅ | ❌ | ✅ | ✅ CrossDesk 敲键盘修 |
| 网络整体断 | ❌ | ❌ | ❌ | ❌ 只能物理接触 |

三条里任意两条同时可用，就能救回第三条。详见 `references/03-three-channel-backup.md`。

---

## 重要警告

- **不要在 Root Patch 之后动 SIP**。OCLP 的补丁依赖特定的 SIP 状态，改了会导致补丁失效甚至无法启动。
- **大版本 OTA 升级前先确认 OCLP 支持**。比如从 15 升到 26（Tahoe），要先看 OCLP 是否已适配，否则升完可能起不来。
- **OCLP 项目本身有长期维护风险**。首席开发者已入职 Apple，核心团队有流失，项目已停止接受捐赠。这不是阻止你用的理由，但要有心理准备：将来某次 macOS 大版本可能没人做补丁。
- **备份、备份、备份**。本仓库的所有步骤都假设你已经有可用的完整备份。

---

## 环境验证过的版本

| 组件 | 版本 |
|---|---|
| OCLP | 2.5.1（2026-09-19 发布） |
| macOS 安装器 | 15.8.3 (24H241)，`InstallAssistant.pkg` 15,667,278,673 字节 |
| CrossDesk 桌面端 | v1.7.10-20261211 arm64 |
| CrossDesk 被控端 | v1.7.10-20261211 x64 |
| macOS 桌面端 | 26.6.2 (arm64, Mac mini) |

---

## 贡献

如果你在其他机型上跑通了，欢迎提 PR 补充机型兼容性记录。请附上：

- `sysctl hw.model` 输出
- 原系统版本 → 目标系统版本
- 显卡型号与 Root Patch 后的 Metal 支持情况
- 遇到的额外问题

---

## License

MIT。见 [LICENSE](LICENSE)。

---

## 免责声明

修改系统引导、替换系统组件、绕过厂商限制，都可能让设备变砖。本仓库记录的是我们在一台设备上成功的流程，不构成任何保证。你自己承担风险。
