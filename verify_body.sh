#!/bin/bash
# 用法：bash verify_body.sh [文件]   默认 /tmp/big.txt
set -u
FILE="${1:-/tmp/big.txt}"
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计" || exit 1

if [ ! -s /tmp/rel_curl.txt ]; then
  curl -s -o /tmp/rel_curl.txt http://mirrors.tuna.tsinghua.edu.cn/ubuntu/dists/noble/Release
fi

if [ ! -s "$FILE" ]; then
  echo "文件不存在或为空：$FILE"
  exit 1
fi

HDR=$(python3 -c "import sys;d=open(sys.argv[1],'rb').read();print(d.find(b'\r\n\r\n')+4)" "$FILE")
TOTAL=$(wc -c < "$FILE")
BODY_LEN=$((TOTAL - HDR))

echo "文件              = $FILE"
echo "总字节            = $TOTAL"
echo "响应头长度        = $HDR（含结尾空行）"
echo "正文长度(实际收到) = $BODY_LEN"
echo "curl 参照文件长度 = $(wc -c < /tmp/rel_curl.txt)"
echo

tail -c "$BODY_LEN" "$FILE" > /tmp/body_imp.txt
if cmp -s /tmp/body_imp.txt /tmp/rel_curl.txt; then
  echo "结论：正文与 curl 下载的原文件逐字节完全一致"
  echo "MD5 一致：$(md5sum /tmp/body_imp.txt | cut -d' ' -f1)"
else
  echo "结论：不一致"
  cmp /tmp/body_imp.txt /tmp/rel_curl.txt | head -3
fi
