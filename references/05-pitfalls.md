# 踩过的坑（血泪清单）

> 全部来自真实操作，不是理论推测。不含真实设备标识或凭据。

## 坑 1：手工解包 OCLP 会漏掉 privileged-helper

我们为了免 sudo，把 pkg 用 `xar` + `cpio` 解出来直接拷到 `/Applications`。结果 OCLP 构建时报：

```
FileNotFoundError: /Library/PrivilegedHelperTools/...privileged-helper
```

手工把 helper 拷过去后，又报：

```
Return Code: 161
OCLP_PHT_ERR_SET_UID_MISSING
```

**根因**：官方 postinstall 脚本做两件事——给 helper 加 setuid 位、给 app 建软链。手工解包全跳过了。

**正确做法**：走官方 pkg 安装，脚本自己会处理。

**如果已经手工装了**：`sudo chmod +s <helper-path>`，确认权限是 `rwsr-xr-x`（小写 s）。

**教训**：省 sudo 的那点时间，最后花了两小时补。

## 坑 2：手工搬运安装器 = 签名封条损坏

我们在一台机器上下载 `InstallAssistant.pkg`，解包取出 app 和 `SharedSupport.dmg`，手工塞进目标机。看起来文件大小都对，但 `startosinstall` 报：

```
Installation cannot proceed because the installer is damaged.
```

对比两端签名：

```
正常: CodeDirectory v=20400 size=640 ... hashes=13+3
损坏: CodeDirectory v=20400 size=352 ... hashes=4+3
```

少了 9 条哈希——手工塞 dmg 改了 app 内容，资源封条失效。

**正确做法**：让目标机自己跑 `softwareupdate --fetch-full-installer`，格式一定对。

**教训**：Apple 的安装器是个整体，不要拆开搬。

## 坑 3：`/tmp` 重启即清

我们把 OCLP 放在 `/tmp/oclp/`，几次重启后它消失了。所有 `open -a /tmp/...` 都报 `No such file`。

**教训**：工具放 `/Applications` 或 `~/.local/`，别放 `/tmp`。下载过程中的临时文件无所谓，但交付物不能留在 `/tmp`。

## 坑 4：国内 SIM 打不开 GitHub / tinyurl

GitHub 直连超时，tinyurl 短链也打不开，`ghfast.top` 镜像可用但返回内容需要验签。

**正确做法**：用镜像时核对 `Content-Length` 与官方一致，下载后验 Developer ID 和 Apple 公证。

**教训**：镜像可用不等于可信，验签是底线。

## 坑 5：GUI 与 MCP 画面流互斥

桌面 CrossDesk GUI 和 MCP 会话同时连被控端，MCP 侧一直：

```
FRAME_TIMEOUT
state: waiting_frame
frames.received: 0
```

断开 GUI 会话后，MCP 立刻 `state: ready`，帧开始递增。

**教训**：同一被控端同时只能有一个画面流。用 agent 前先断开人工 GUI。

## 坑 6：授权范围选错，无法升级

授权面板选了「仅查看画面」，会话 `control: false`。之后调：

```python
crossdesk_set_control(session_id, enabled=True)
# → CONTROL_DENIED
```

工具说明里写得清楚："Cannot upgrade an observe-only connection"。

**教训**：一次性授权，必须当场选对。

## 坑 7：原生 `<select>` 点不动

授权面板的「授权范围」是浏览器原生 select。弹出层是独立窗口层：

- `screencapture -l <window-id>` 抓不到它
- 后台点击坐标点不中
- 键盘投递系统不确认

试了七八种坐标和方式全失败。

**教训**：这一步必须人工点。AI 识别到"原生 select + 后台环境"就该停手，不要耗时间。

## 坑 8：Accessibility 开关蓝了但没生效

系统设置里开关显示蓝色，CrossDesk 弹窗仍显示 "Open settings"，MCP 探测：

```
accessibility_permission: false
tree: false
windows: false
```

**修法**：开关关掉 → 再打开 → `⌘Q` 完全退出 app → 重新打开。之后变成 `true`。

**教训**：TCC 授权要"关→开"才重新落库，视觉状态会骗人。

## 坑 9：`get_session` 的 state 会骗人

被控端 CrossDesk 进程被 SIGKILL 后：

```python
crossdesk_get_session(...)
# → state: ready, transport_state: connected
# 但截图实际报 SESSION_CLOSED
```

缓存延迟导致状态字段滞后。

**教训**：判断死活只看截图能否成功。

## 坑 10：CrossDesk 忽略 SIGTERM

```bash
killall CrossDesk     # 无效，进程还在
kill -9 <pid>         # 成功
```

**教训**：远程重启用 `kill -9`。

## 坑 11：ID 要看被控端屏幕

主控端 CrossDesk 窗口里显示的「本机 ID」是主控端自己的。我们从桌面读到 `572...`，以为是被控端的，连过去变成"自己连自己"——窗口标题显示的是主控端主机名。

被控端的真实 ID 要在**被控端本机屏幕**上读。

**教训**：远控配对时，"本机"永远是屏幕前那台。

## 坑 12：`observation_id` 30 秒过期

```python
crossdesk_action(observation_id=old_id, ...)
# → INVALID_ARGUMENT
```

截图返回的 `observation_id` 有效期 30 秒。

**教训**：每个动作前重新截图。

## 坑 13：`sequence` 组合动作易报错

包含 `mouse_down` / `mouse_up` 的 `sequence` 经常 `INVALID_ARGUMENT`。单个动作（move / hotkey / key_press）都稳。

**教训**：宁可多发几次单动作，别图省事用组合。

## 坑 14：工具参数名不一致

| 工具 | 分页/幂等参数 |
|---|---|
| `clipboard_set` | `operation_id` 必填 |
| `files_list` | `request_id`（分页） |
| `files_status` | `operation_id`（查进度） |

**教训**：每个工具单独看 schema，别假设命名一致。

## 坑 15：解包安装 CrossDesk 导致身份错乱

手工解包安装的 CrossDesk，被控端 GUI 显示的 ID 和主控端相同（实际上是读错身份源）。虽然 `~/.config/CrossDesk/lan/identity.json` 里的 `device_id` 是正确的、独立的，但 GUI 层读的是另一套。

官方 `installer -pkg` 安装后 ID 正常。

**教训**：远程控制类软件尤其要走官方安装，身份绑定逻辑不在 app 里。

---

## 通用教训

如果只能记住三句话：

1. ** Apple 的东西整体搬，别拆开搬**（安装器、app 封条）
2. **状态字段会骗人，副作用不会**（截图、实际文件、实际按键）
3. **一次性选择要当场确认清楚**（授权范围、setuid、机型标识符）
