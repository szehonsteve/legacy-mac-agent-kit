# 作为 Agent Skill 安装到各平台

`SKILL.md` 用的是通用 frontmatter 格式（`name` + `description` + 正文），
可以被 WorkBuddy、Claude Code、Codex、OpenCode、Hermes、Qoder 等平台直接加载。
正文里的 `references/` 和 `scripts/` 用相对路径引用，所以**整个仓库目录要一起放进去**，不能只拷 SKILL.md。

## 通用安装方式（推荐）

所有平台都是同一个动作：把仓库克隆到该平台的 skills 目录下。

```bash
git clone https://github.com/szehonsteve/legacy-mac-agent-kit.git <skills-dir>/legacy-mac-agent-kit
```

其中 `<skills-dir>` 按平台填下表的路径。

## 各平台路径

| 平台 | Skills 目录 | 完整命令 |
|---|---|---|
| **WorkBuddy** | `~/.workbuddy-ai/skills/` | `git clone <repo> ~/.workbuddy-ai/skills/legacy-mac-agent-kit` |
| **Claude Code** | `~/.claude/skills/` | `git clone <repo> ~/.claude/skills/legacy-mac-agent-kit` |
| **Codex** | `~/.codex/skills/` | `git clone <repo> ~/.codex/skills/legacy-mac-agent-kit` |
| **OpenCode** | `~/.config/opencode/skills/` | `git clone <repo> ~/.config/opencode/skills/legacy-mac-agent-kit` |
| **Hermes** | `~/.hermes/skills/` | `git clone <repo> ~/.hermes/skills/legacy-mac-agent-kit` |
| **Qoder** | `~/.qoder/skills/` | `git clone <repo> ~/.qoder/skills/legacy-mac-agent-kit` |

`<repo>` = `https://github.com/szehonsteve/legacy-mac-agent-kit.git`

**注意**：如果你的平台还有 `~/.workbuddy/skills/` 这类目录（不带 `-ai` 后缀），那是另一套配置，按你实际使用的那个来。不确定就两个都放，不冲突。

## 验证安装成功

### WorkBuddy

新开一个会话，问一句"老 Mac 怎么升 macOS 15"，模型应自动命中这个 skill。
或者用内置的技能管理接口确认状态为 enabled。

### Claude Code

```bash
ls ~/.claude/skills/legacy-mac-agent-kit/SKILL.md
claude mcp list    # 如果是 MCP 方式接入，这里能看到
```

新会话里触发词（"OCLP"、"白屏"、"老 Mac 升级"）应能唤起。

### Codex / OpenCode / Hermes / Qoder

同样检查 SKILL.md 是否在位，然后新开会话用触发词试。

```bash
test -f <skills-dir>/legacy-mac-agent-kit/SKILL.md && echo OK
```

## 触发词（已写进 SKILL.md 的 description）

```
老 Mac 升级 / 旧 MacBook 升级 macOS / OCLP / OpenCore Legacy Patcher /
白屏 / installer is damaged / SET_UID_MISSING /
CrossDesk 部署 / agent 远控 / 老 Mac 改 agent 设备
```

模型遇到这些词会自动加载这份 skill，拿到完整的决策树和避坑清单。

## 作为 MCP 服务接入（另一种用法）

如果你想让 agent 直接调用远控能力（而不是只拿到知识），要装的是 CrossDesk MCP，不是本 skill：

```json
{
  "mcpServers": {
    "crossdesk": {
      "command": "<node-binary>",
      "args": [
        "<path-to>/@chunkdash/crossdesk-mcp/dist/main.js",
        "serve", "--stdio"
      ]
    }
  }
}
```

两者关系：

- **本 skill** = 知识层。告诉 agent 怎么做、有哪些坑、判断依据是什么。
- **CrossDesk MCP** = 能力层。让 agent 真的能截图、点击、输入、传文件。

详见 `02-remote-control-setup.md`。

## 更新

```bash
cd <skills-dir>/legacy-mac-agent-kit && git pull
```

因为是按 git 克隆安装的，上游更新一条命令就能拉下来。

## 卸载

```bash
rm -rf <skills-dir>/legacy-mac-agent-kit
```

## 各平台实际支持情况（2026-12-13 本机实测）

| 平台 | 标准 skill 目录 | 本机安装状态 |
|---|---|---|
| WorkBuddy | `~/.workbuddy-ai/skills/` | ✅ 已装并验证识别 |
| WorkBuddy（备用目录） | `~/.workbuddy/skills/` | ✅ 已装 |
| Codex | `~/.codex/skills/` | ✅ 已装 |
| Claude Code | `~/.claude/skills/` | 目录存在，按上表安装即可 |
| Hermes | `~/.hermes/skills/` | ✅ 已装 |
| Qoder | `~/.qoder/skills/` | ✅ 已装 |
| OpenCode | `~/.config/opencode/skills/` | ✅ 已装 |
| DSH (DeepSeek Harness) | 无标准 skill 目录 | ⚠️ Cordis 插件体系，不读独立 SKILL.md，安装无效 |
| CodexHost | 有 skill-duck 扩展 | ⚠️ 通过扩展管理，不是标准目录 |
| QwenWork | 应用内有 qwapps skills | ⚠️ 属应用内部资源目录，不建议塞入 |
| PenguinHarness | 无 skill 目录 | ⚠️ 无 SKILL.md 加载机制 |
| Marvis / Doubao | 无 | ❌ 是应用，不是 coding agent，无 skill 概念 |

**"无标准目录"的平台怎么办**：它们仍可通过 MCP 接入 CrossDesk 获得远控能力（见 `02-remote-control-setup.md`），
或直接读取本仓库的 references 文档作为知识来源。把 SKILL.md 硬塞进非标准目录不会产生效果。

## 常见问题

**装了但模型没触发**：新开会话。大部分平台在会话启动时扫描 skills 目录，运行中不会热加载。

**触发了但说找不到 references**：说明只拷了 SKILL.md，没拷整个目录。重新用 git clone 装。

**想改触发词**：编辑 SKILL.md frontmatter 里的 `description` 字段，加上你的场景词。

**多个平台都装**：完全没冲突，各读各的目录。
