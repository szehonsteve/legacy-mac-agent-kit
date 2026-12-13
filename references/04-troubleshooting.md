# 故障速查（按症状索引）

> 无真实凭据或地址。

## 升级阶段

### `FileNotFoundError: privileged-helper`

**症状**：OCLP 构建时报错，缺 `/Library/PrivilegedHelperTools/...privileged-helper`。

**根因**：手工从 pkg 解包 app，跳过了官方 postinstall 脚本。

**修法**：走官方 pkg 安装。如果已经手工装了，从原始 pkg 的 Payload 取出 helper，放到系统目录并加 setuid：

```bash
sudo chmod +s /Library/PrivilegedHelperTools/<helper-name>
ls -l /Library/PrivilegedHelperTools/<helper-name>
# 期望：-rwsr-xr-x  root  wheel ...
# 注意是小写 s。大写 S 表示执行位没开，补 chmod 6755
```

### `SET_UID_MISSING`（返回码 161）

**症状**：helper 文件在，但 OCLP 仍拒绝调用。

**根因**：setuid 位没设。官方 postinstall 脚本核心就做两件事：`chmod +s` helper、给 app 建软链。

**修法**：同上，`chmod +s`。

### `installer is damaged`

**症状**：`startosinstall` 拒绝执行，说安装器损坏。

**根因**：手工搬运/解包安装器破坏签名资源封条。判断方法：

```bash
codesign -dv --verbose=4 "/Applications/Install macOS Sequoia.app" 2>&1 | grep CodeDirectory
```

正常应该是 `hashes=13+3` 左右；如果只有 `4+3`，封条坏了。

**修法**：删掉那份，在目标机上跑 `softwareupdate --fetch-full-installer --full-installer-version <版本>` 自己下。

### 白屏 / 界面极卡 / 光标一顿一顿

**根因**：OCLP Root Patch 没跑，显卡无加速。

**修法**：打开 OCLP → `Post-Install Root Patch` → 跑完重启。验证：

```bash
system_profiler SPDisplaysDataType | grep Metal
# 应有 Metal Support: Metal 2
```

首次索引 + 远控软件占 CPU 也会让光标卡，但那是一过性的；白屏是持续的，只有 Root Patch 能治。

### 国内网络下 GitHub/tinyurl 打不开

用镜像，但**必须验签**：

```bash
curl -sIL "https://ghfast.top/<github-release-url>" | grep -iE "^HTTP|content-length"
# 必须与官方 Content-Length 一致
```

下载后：

```bash
pkgutil --check-signature <file>.pkg
codesign --verify --deep --strict <extracted-app>
```

Developer ID 和 Apple 公证都对才可信。

## 部署阶段

### `list_devices` 返回空

这是正常的——它是**本地已授权设备簿**，不是在线发现。必须走一次 `crossdesk_open` 面板授权。

### `CONTROL_DENIED`

授权时选了「仅查看画面」，会话 `control_allowed=false`，无法事后升级。

**修法**：断开会话，重新 `crossdesk_open`，这次选「允许 Agent 操作」。

### `DEVICE_NOT_FOUND`（connect 时）

设备簿里没有这个 alias。检查 `crossdesk_list_devices` 的返回值，alias 必须完全匹配。

### Accessibility 权限显示蓝色但 app 仍提示未授权

系统设置里开关蓝 ≠ 落库。

**修法**：关掉 → 再打开 → `⌘Q` 完全退出 app → 重新打开。验证用 MCP 探测：

```python
crossdesk_desktop(session_id, operation="capabilities")
# accessibility_permission 应为 true
```

### `FRAME_TIMEOUT` / `state: waiting_frame`

主控端 GUI 和被控端 MCP 可能在抢同一个画面流。

**修法**：断开其中一个。用 agent 时就断开 GUI；用人工时就断开 MCP 会话。

## MCP 工具调用阶段

### `INVALID_ARGUMENT`（action 调用）

三个常见原因：

| 原因 | 修法 |
|---|---|
| `observation_id` 过期（30 秒） | 每次动作前重新截图取新 ID |
| `sequence` 里 `mouse_down`/`mouse_up` 结构不对 | 改用单动作逐个发 |
| `clipboard_set` 缺 `operation_id` | 补一个幂等键 |

### `SESSION_NOT_FOUND`

被控端 CrossDesk 重启过，旧 session_id 失效。重新 `crossdesk_connect` 拿新 SID。

### `files_list` / `files_status` 报错

两者参数名不同：

- `files_list` 用 `path` + `request_id`（分页）
- `files_status` 用 `operation_id`（查进度）

别混用。

### `system_command` 不支持我要的命令

出于安全，它只支持 `lock` 和 `send_sas`，不能跑任意 shell。

跑命令走 SSH。

## 诊断心法

**永远用副作用验证，不要用状态字段验证。**

- 判断画面通不通 → 实际调一次截图，别信 `state`
- 判断键盘通不通 → 发一个可见动作（如打开某个窗口），看截图变化
- 判断文件传输成功没 → 在另一端实际 `ls` 一下，别只看工具返回的 `completed`
- 判断权限生效没 → 看 app 内的实际提示，别只看系统设置开关
