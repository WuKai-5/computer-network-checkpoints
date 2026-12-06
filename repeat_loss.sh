#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check4" || exit 1
REQ='GET /ubuntu/dists/noble/Release HTTP/1.1\r\nHost: mirrors.tuna.tsinghua.edu.cn\r\nConnection: close\r\n\r\n'
for i in 1 2 3 4; do
  T0=$(date +%s%3N)
  ( printf "$REQ"; sleep 10 ) | timeout 90 ./build/wsl/apps/tcp_ipv4 -Lu 0.10 -Ld 0.10 \
      mirrors.tuna.tsinghua.edu.cn 80 > /tmp/l10_$i.txt 2>/tmp/l10_$i.err
  RC=$?
  T1=$(date +%s%3N)
  BYTES=$(wc -c < /tmp/l10_$i.txt)
  FIN=$(grep -c "inbound stream from .* finished cleanly" /tmp/l10_$i.err)
  printf "第%d次: 退出码=%d 耗时=%dms 字节=%d inbound_cleanly=%d\n" "$i" "$RC" "$((T1-T0))" "$BYTES" "$FIN"
done
