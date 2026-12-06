#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check4" || exit 1
for f in /tmp/retry_0.05.txt /tmp/retry_0.10.txt; do
  echo "--- $f"
  grep -a "Content-Length" "$f" | head -2
  echo "总字节: $(wc -c < "$f")"
  echo "尾部 48 字节:"
  tail -c 48 "$f" | od -c | head -5
done
echo "=== 与 curl 参照比对 ==="
bash verify_body.sh /tmp/retry_0.10.txt
