#!/bin/bash
# checkpoint 4 (实验五) 真实网络互操作验证脚本
set -u
ROOT="/mnt/d/.a学习/计算机网络实验报告/课程设计"
cd "$ROOT/check4" || exit 1
OUT="$ROOT/实验五-互操作记录.txt"
PCAP="$ROOT/实验五-tun144抓包.pcap"
APP=./build/wsl/apps/tcp_ipv4

: > "$OUT"

echo "=== 0) 环境 ===" | tee -a "$OUT"
ip -br addr show tun144 | tee -a "$OUT"
cat /proc/sys/net/ipv4/ip_forward | sed 's/^/ip_forward=/' | tee -a "$OUT"
echo | tee -a "$OUT"

echo "=== 1) 小请求：cs144.keithw.org /hello ===" | tee -a "$OUT"
printf 'GET /hello HTTP/1.1\r\nHost: cs144.keithw.org\r\nConnection: close\r\n\r\n' \
  | timeout 90 $APP cs144.keithw.org 80 2>&1 | tee -a "$OUT"
echo | tee -a "$OUT"

echo "=== 2) 抓包 + 大文件：mirrors.aliyun.com Release (约 250KB) ===" | tee -a "$OUT"
rm -f "$PCAP"
tcpdump -n -i tun144 -s 0 -w "$PCAP" >/dev/null 2>&1 &
TPID=$!
sleep 1
timeout 120 $APP mirrors.aliyun.com 80 <<'EOF' 2>&1 | tee -a "$OUT"
GET /ubuntu/dists/noble/Release HTTP/1.1
Host: mirrors.aliyun.com
Connection: close

EOF
sleep 2
kill $TPID 2>/dev/null
wait $TPID 2>/dev/null
ls -l "$PCAP" | tee -a "$OUT"
echo | tee -a "$OUT"

echo "=== 3) 抓包报文分布（tshark） ===" | tee -a "$OUT"
tshark -r "$PCAP" -n -q -z io,stat,0 2>/dev/null | tee -a "$OUT"
echo "--- TCP 标志位序列（前 20 条） ---" | tee -a "$OUT"
tshark -r "$PCAP" -n -Y tcp 2>/dev/null | head -20 | tee -a "$OUT"
echo "--- 连接建立/关闭全过程（前 12 个 TCP 报文） ---" | tee -a "$OUT"
tshark -r "$PCAP" -n -Y "tcp.flags.syn==1 || tcp.flags.fin==1" 2>/dev/null | head -12 | tee -a "$OUT"
echo | tee -a "$OUT"

echo "=== 4) 双向 3%% 丢包下的重传（example.com） ===" | tee -a "$OUT"
printf 'GET / HTTP/1.1\r\nHost: example.com\r\nConnection: close\r\n\r\n' \
  | timeout 120 $APP -Lu 0.03 -Ld 0.03 example.com 80 2>&1 | tee -a "$OUT"
echo | tee -a "$OUT"

echo "=== 完成 ===" | tee -a "$OUT"
chown kk:kk "$OUT" "$PCAP" 2>/dev/null
exit 0
