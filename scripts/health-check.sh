#!/bin/bash
# 三通道健康检查：SSH + 被控端关键进程 + 本机远控进程
# 用法: ./health-check.sh <user> <lan-ip>
#   SSH 需预先配置密钥免密

set -uo pipefail
USER="${1:?用法: $0 <user> <lan-ip>}"
HOST="${2:?用法: $0 <user> <lan-ip>}"
TARGET="$USER@$HOST"

echo "=== 三通道健康检查 ==="
echo "目标: $TARGET"
echo

PASS=0; FAIL=0
ok(){ echo "  [OK]   $1"; PASS=$((PASS+1)); }
bad(){ echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }

echo "1) SSH 通道"
if timeout 8 ssh -o BatchMode=yes -o ConnectTimeout=5 "$TARGET" "echo alive" >/dev/null 2>&1; then
  ok "SSH 可登录"
else
  bad "SSH 不通"
fi

echo
echo "2) 被控端系统"
if VER=$(timeout 8 ssh -o BatchMode=yes -o ConnectTimeout=5 "$TARGET" "sw_vers -productVersion" 2>/dev/null); then
  ok "系统版本 $VER"
else
  bad "取不到系统版本"
fi

echo
echo "3) 被控端进程"
for PROC in CrossDesk DuoDesk; do
  if timeout 8 ssh -o BatchMode=yes -o ConnectTimeout=5 "$TARGET" "pgrep -f '$PROC' >/dev/null" 2>/dev/null; then
    ok "$PROC 在运行"
  else
    bad "$PROC 未运行"
  fi
done

echo
echo "4) 本机远控进程"
for PROC in CrossDesk DuoDesk; do
  if pgrep -f "$PROC" >/dev/null 2>&1; then
    ok "本机 $PROC 在运行"
  else
    bad "本机 $PROC 未运行"
  fi
done

echo
echo "=== 汇总: $PASS 通过 / $FAIL 失败 ==="
(( FAIL == 0 )) || exit 1
