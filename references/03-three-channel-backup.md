# 三通道备份架构

> 无真实设备标识或地址。所有示例用占位符。

## 为什么需要三条

单通道远控的根本问题：**通道挂了，你就失去了修复它的手段**。

比如远程桌面软件崩了，如果你只有这一条路，就只能物理跑到那台机器前。三条互相独立的通道能打破这个死循环。

## 通道选型

| 通道 | 依赖 | 能力 | 典型延迟 | 定位 |
|---|---|---|---|---|
| **CrossDesk MCP** | 被控端 CrossDesk + 云端信号服务 | 截图、点击、键盘、剪贴板、文件传输、窗口树 | 4–100ms | agent 自动化 |
| **SSH** | 被控端 sshd + 局域网 | 任意 shell、文件读写、进程管理 | <10ms | 运维抢修、跑脚本 |
| **人工远控工具** | 两端客户端 + 配对 | 画面、键鼠、剪贴板、文件传输 | 4–6ms | 人工接管、画质优先 |

**关键要求：三条必须走不同协议栈**。如果两条都依赖同一个云端服务，那个服务挂了就一起挂。

## 故障矩阵（实测）

| 故障 | MCP | SSH | 人工远控 | 能否恢复 |
|---|---|---|---|---|
| 被控端 CrossDesk 崩溃 | ❌ | ✅ | ✅ | ✅ SSH 重启它 |
| 人工远控工具崩溃 | ✅ | ✅ | ❌ | ✅ 任一通道 |
| SSH 挂了 | ✅ | ❌ | ✅ | ✅ MCP 敲键盘修 |
| 整体网络断 | ❌ | ❌ | ❌ | ❌ 只能物理接触 |

实测验证方法：

```bash
# 杀掉人工远控客户端，看 MCP/SSH 是否仍正常
ssh <user>@<lan-ip> "killall -9 <remote-tool>"
# 然后调 crossdesk_screenshot 和 ssh echo，都应成功

# 杀掉 CrossDesk，看 SSH 是否仍可用
ssh <user>@<lan-ip> "kill -9 \$(pgrep -f 'CrossDesk.app/Contents/MacOS/CrossDesk')"
ssh <user>@<lan-ip> "echo SSH_OK"   # 应成功
```

## 故障切换决策树

```
设备失联
├─ 试 MCP 截图
│  ├─ 成功 → 用 agent 排查（可开终端、可传文件）
│  └─ 失败（SESSION_CLOSED / FRAME_TIMEOUT）
│     ├─ 先查：主控端 GUI 是否也连着？（GUI 与 MCP 互斥）
│     │  └─ 是 → 点 GUI 里的断开按钮，MCP 恢复
│     ├─ 再查：被控端 CrossDesk 进程还在吗？
│     │  └─ ssh <user>@<lan-ip> "pgrep -f CrossDesk"
│     │     ├─ 不在 → ssh ... "open -a /Applications/CrossDesk.app"
│     │     └─ 在但卡死 → ssh ... "kill -9 <pid>" 再启动
│     └─ SSH 也不通 → 用人工远控工具接管
└─ 试 SSH
   ├─ 通 → 优先诊断（最快、信息最全）
   └─ 不通 → 用 MCP 或人工远控看画面判断（网络？死机？黑屏？）
```

## 恢复命令速查

```bash
# CrossDesk：注意它忽略 SIGTERM，killall 无效
ssh <user>@<lan-ip> "killall CrossDesk"                          # 无效
ssh <user>@<lan-ip> "kill -9 \$(pgrep -f 'CrossDesk.app/Contents/MacOS/CrossDesk')"
ssh <user>@<lan-ip> "open -a /Applications/CrossDesk.app"

# SSH 服务本身（需 sudo，且 SSH 已断时要用其他通道手敲）
sudo systemsetup -setremotelogin on
```

```python
# MCP 重连（被控端重启后旧 session_id 会失效）
crossdesk_connect({"device_alias":"<device-id>","mode":"control"})
```

## 开机自启配置

被控端加 LaunchAgent：

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>local.crossdesk.agent</string>
  <key>ProgramArguments</key>
  <array><string>/Applications/CrossDesk.app/Contents/MacOS/CrossDesk</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><false/>
  <key>ProcessType</key><string>Interactive</string>
</dict>
</plist>
```

```bash
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/local.crossdesk.agent.plist
launchctl list | grep crossdesk
plutil -lint ~/Library/LaunchAgents/local.crossdesk.agent.plist
```

**注意**：加载后如果已经有手动启动的实例，会出现两个进程。杀掉多余的那个，或者先退出手动实例再加载。

## 一个必须记住的判断规则

**不要用 `get_session` 的 `state` 判断被控端死活。** 进程被杀掉后，它仍可能返回 `state: ready`（缓存延迟）。唯一可靠的判断是**实际调一次截图**：成功才是在线，报 `SESSION_CLOSED` / `SESSION_NOT_FOUND` 就是断了。
