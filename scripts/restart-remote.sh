#!/bin/bash
# 通过 SSH 重启被控端的远控客户端
# 用法: ./restart-remote.sh <user> <lan-ip> crossdesk|duodesk
#
# 注意: CrossDesk 忽略 SIGTERM，必须先 SIGKILL

set -euo pipefail
USER="${1:?用法: $0 <user> <lan-ip> <crossdesk|duodesk>}"
HOST="${2:?用法: $0 <user> <lan-ip> <crossdesk|duodesk>}"
APP="${3:?用法: $0 <user> <lan-ip> <crossdesk|duodesk>}"
TARGET="$USER@$HOST"

case "$APP" in
  crossdesk)
    echo "重启被控端 CrossDesk..."
    timeout 20 ssh -o BatchMode=yes "$TARGET" \
      "kill -9 \$(pgrep -f 'CrossDesk.app/Contents/MacOS/CrossDesk') 2>/dev/null || true; sleep 1; open -a /Applications/CrossDesk.app; sleep 3; pgrep -f 'CrossDesk.app/Contents/MacOS/CrossDesk' | head -1"
    ;;
  duodesk)
    echo "重启被控端 DuoDesk..."
    timeout 20 ssh -o BatchMode=yes "$TARGET" \
      "killall -9 DuoDesk 2>/dev/null || true; sleep 1; open -a /Applications/DuoDesk.app; sleep 3; pgrep -f 'DuoDesk.app/Contents/MacOS/DuoDesk' | head -1"
    ;;
  *)
    echo "未知应用: $APP （只支持 crossdesk / duodesk）"
    exit 1
    ;;
esac

echo "完成。注: 重启后旧 MCP session_id 会失效，需重新 connect。"
