#!/bin/bash
set -u
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check4" || exit 1
REQ='GET /ubuntu/dists/noble/Release HTTP/1.1\r\nHost: mirrors.tuna.tsinghua.edu.cn\r\nConnection: close\r\n\r\n'

for LOSS in 0.05 0.10; do
  echo "=== 丢包率 $LOSS ==="
  START=$(date +%s)
  ( printf "$REQ"; sleep 30 ) | timeout 150 ./build/wsl/apps/tcp_ipv4 -Lu $LOSS -Ld $LOSS \
      mirrors.tuna.tsinghua.edu.cn 80 > /tmp/retry_$LOSS.txt 2>/tmp/retry_$LOSS.err
  RC=$?
  END=$(date +%s)
  echo "退出码=$RC 耗时=$((END-START))s 收到字节=$(wc -c < /tmp/retry_$LOSS.txt)"
  grep -E "inbound stream .* finished|TCP connection finished|done\." /tmp/retry_$LOSS.err | tail -4
  echo
done
