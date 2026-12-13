#!/bin/bash
# 校验 macOS 安装器签名与资源封条完整性
# 用法: ./verify-installer.sh [安装器.app 路径]
#   默认: /Applications/Install macOS Sequoia.app

set -uo pipefail
APP="${1:-/Applications/Install macOS Sequoia.app}"

if [[ ! -d "$APP" ]]; then
  echo "[FAIL] 找不到安装器: $APP"
  exit 1
fi

echo "校验: $APP"
echo

echo "=== 签名状态 ==="
pkgutil --check-signature "$APP" 2>&1 | head -3

echo
echo "=== 资源封条 ==="
INFO=$(codesign -dv --verbose=4 "$APP" 2>&1 | grep -E "CodeDirectory|hashes")
echo "$INFO"

if echo "$INFO" | grep -qE "hashes=1[0-9]\+|hashes=[2-9][0-9]\+"; then
  echo
  echo "[OK] 资源封条哈希数量正常"
else
  echo
  echo "[FAIL] 哈希数量异常（疑似手工搬运破坏封条）"
  echo "修法: 删除这份，在目标机跑 softwareupdate --fetch-full-installer"
  exit 1
fi

echo
echo "=== SharedSupport ==="
DMG="$APP/Contents/SharedSupport/SharedSupport.dmg"
if [[ -f "$DMG" ]]; then
  file "$DMG" | cut -c1-100
  stat -f "大小: %z 字节" "$DMG" 2>/dev/null || stat -c "大小: %s 字节" "$DMG"
else
  echo "[FAIL] 缺 SharedSupport.dmg"
  exit 1
fi
