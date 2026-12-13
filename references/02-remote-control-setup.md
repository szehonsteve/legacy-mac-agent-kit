# 远控通道部署：CrossDesk + MCP

> 本文件不含真实设备 ID、密码、内网地址。所有示例用 `<...>` 占位符。

## 1. 选对架构

| 端 | CPU | 需要的包 |
|---|---|---|
| 你的主力桌面 | Apple Silicon | `crossdesk-macos-arm64-<版本>.pkg` |
| 老 Mac 被控端 | Intel | `crossdesk-macos-x64-<版本>.pkg` |

**Intel 机器必须装 x64 包**。从官网下载页取直链：

```bash
curl -sL https://www.crossdesk.cn/download | grep -oE 'https://downloads\.crossdesk\.cn/[^"]*x64[^"]*\.pkg'
```

## 2. 验签（必做）

```bash
pkgutil --check-signature crossdesk-macos-x64-<版本>.pkg
```

期望输出：

```
Status: signed by a developer certificate issued by Apple for distribution
Notarization: trusted by the Apple notary service
Certificate Chain:
  1. Developer ID Installer: Hangzhou ChunkDash Technology Co., Ltd. (...)
```

签名不对就别装。

## 3. 安装（走官方 installer）

```bash
sudo installer -pkg crossdesk-macos-x64-<版本>.pkg -target /
```

**不要**手工解包取 app。我们实测过手工解包会导致设备身份读取异常——被控端 GUI 显示错误的 ID，和主控端撞成同一个，连过去变成"自己连自己"。官方 installer 不会出这个问题。

验证：

```bash
pgrep -fl 'CrossDesk.app/Contents/MacOS/CrossDesk'
defaults read /Applications/CrossDesk.app/Contents/Info CFBundleShortVersionString
```

## 4. 拿设备 ID（在被控端本机屏幕上看）

这一步容易搞混：**一定要在被控端的屏幕上读它的「本机 ID」**，不要在主控端的窗口里读——主控端显示的是它自己的 ID。

被控端 CrossDesk 窗口 → `Local Desktop` / `本桌面` 卡片 → `Local ID` 那一行，三段数字共 9 位。密码在同一卡片的 `Fixed password`（点眼睛图标显示）。

把这两串**通过私密渠道**交给需要连接的人。不要写进共享文档、代码仓库或团队记忆。

## 5. 授予系统权限（被控端）

CrossDesk 会弹权限请求。必须给：

| 权限 | 位置 | 作用 |
|---|---|---|
| Screen Recording | `System Settings → Privacy & Security → Screen Recording` | 共享画面 |
| Accessibility | `System Settings → Privacy & Security → Accessibility` | 远程键鼠控制 |

**Accessibility 的坑**：开关显示蓝色 ≠ 真正生效。判断依据是 CrossDesk 权限弹窗里那行是否变成绿色 ✓ Granted。如果没变：

1. 把开关**关掉，再打开**
2. `⌘Q` 完全退出 CrossDesk
3. 重新打开

`Privacy & Security` 里的 Accessibility 才是 App 授权列表；顶级 `Accessibility` 页里的 Voice Control / Pointer Control 是系统辅助功能设置，跟这个无关。

## 6. MCP 服务端（主控端）

MCP 包已发布到 npm，不需要 GitHub 登录：

```bash
npm install @chunkdash/crossdesk-mcp@0.2.0
```

典型 MCP 配置（以 Claude Code 为例）：

```json
{
  "mcpServers": {
    "crossdesk": {
      "command": "<node-binary>",
      "args": [
        "<path-to>/@chunkdash/crossdesk-mcp/dist/main.js",
        "serve", "--stdio",
        "--panel", "browser",
        "--browser-launch", "host"
      ]
    }
  }
}
```

验证握手与工具数：

```json
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"probe","version":"1"}}}
```

期望 `serverInfo.name = crossdesk-mcp`，工具数 31。

## 7. MCP 授权（一次性，选错要重来）

```python
crossdesk_open({})   # 无参数，弹出本地浏览器授权面板
```

面板里填：

- 设备 ID：被控端的 9 位 ID
- 访问密码：被控端的固定密码
- **授权范围：必须选「允许 Agent 操作」**
- 勾「保存设备」
- 勾「允许下次自动连接」
- **不要勾**「保存锁屏密码并允许自动解锁」——那是把系统登录密码交给 agent，风险等级完全不同
- 点「授权并连接」

**授权范围不可事后升级**：选了「仅查看画面」→ `control_allowed=false`，之后 `set_control` 只会返回 `CONTROL_DENIED`。只能断开重授权。

**原生 select 点不动**：授权范围是浏览器原生 `<select>`，弹出层是独立窗口，截图抓不到、后台点击点不中。这一步**必须人工点选**，别让 AI 在上面耗时间。

授权成功后验证：

```python
crossdesk_connect({"device_alias":"<device-id>","mode":"control"})
# → control: True, control_allowed: True, state: ready
crossdesk_screenshot({"session_id":"<session-id>"})
# → 返回 1280x800 左右的真实画面
```

勾了「保存设备」后，设备簿持久化，以后直接 `crossdesk_connect` 即可，**不需要再走面板**。

## 8. 能力验证清单

按这个顺序逐项测，全过才算部署完成：

```python
crossdesk_screenshot(...)              # 画面
crossdesk_desktop(operation="windows") # 窗口树
crossdesk_clipboard_get(...)           # 读剪贴板
crossdesk_clipboard_set(..., operation_id="test-1", text="...")  # 写剪贴板
crossdesk_action(..., action={"type":"hotkey","keys":["META","N"]})  # 键盘
crossdesk_files_list(...)              # 文件列表
crossdesk_files_transfer(direction="upload", ...)  # 文件传输
```

每个工具的完整参数见 `04-troubleshooting.md`。
