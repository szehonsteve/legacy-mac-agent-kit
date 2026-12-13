#!/bin/bash
# 检查当前 Mac 机型是否适合走本仓库的升级路径
# 用法: ./check-model.sh

set -euo pipefail

MODEL=$(sysctl -n hw.model)
MEM_BYTES=$(sysctl -n hw.memsize)
MEM_GB=$(( MEM_BYTES / 1024 / 1024 / 1024 ))
FREE_GB=$(df -g / | awk 'NR==2 {print $4}')

echo "机型标识符 : $MODEL"
echo "内存       : ${MEM_GB} GB"
echo "可用磁盘   : ${FREE_GB} GB"
echo

WARN=0
if [[ "$MODEL" != MacBookPro* ]] && [[ "$MODEL" != Macmini* ]] && [[ "$MODEL" != iMac* ]] && [[ "$MODEL" != MacBookAir* ]]; then
  echo "[!] 未识别的常见机型前缀，请人工查 OCLP 支持表"
  WARN=1
fi

if (( MEM_GB < 8 )); then
  echo "[!] 内存低于 8GB，跑 Sequoia 会吃力（官方最低 3GB，实测建议 8GB+）"
  WARN=1
fi

if (( FREE_GB < 32 )); then
  echo "[!] 可用磁盘低于 32GB，可能装不下安装器"
  WARN=1
fi

echo
echo "下一步：查 https://dortania.github.io/OpenCore-Legacy-Patcher/MODELS.html"
echo "确认 $MODEL 在支持表内，且无 Legacy Metal 警告。"
echo
if (( WARN == 0 )); then
  echo "本地前置条件基本满足。"
else
  echo "存在警告项，请先处理再继续。"
fi
