#!/bin/bash
# checkpoint 4 第二轮：大文件传输 + 高丢包重传验证
set -u
ROOT="/mnt/d/.a学习/计算机网络实验报告/课程设计"
cd "$ROOT/check4" || exit 1
OUT="$ROOT/实验五-互操作记录.txt"
APP=./build/wsl/apps/tcp_ipv4

echo | tee -a "$OUT"
echo "=== 5) 大文件（清华镜像 Release，约 250KB）+ 抓包 ===" | tee -a "$OUT"
PCAP="$ROOT/实验五-大文件抓包.pcap"
rm -f "$PCAP"
tcpdump -n -i tun144 -s 0 -w "$PCAP" >/dev/null 2>&1 &
TPID=$!
sleep 1
timeout 150 $APP mirrors.tuna.tsinghua.edu.cn 80 <<'EOF' 2>&1 | tee -a "$OUT"
GET /ubuntu/dists/noble/Release HTTP/1.1
Host: mirrors.tuna.tsinghua.edu.cn
Connection: close

EOF
sleep 2
kill $TPID 2>/dev/null; wait $TPID 2>/dev/null
ls -l "$PCAP" | tee -a "$OUT"
echo "--- 报文统计 ---" | tee -a "$OUT"
tshark -r "$PCAP" -n -q -z io,stat,0 2>/dev/null | tail -8 | tee -a "$OUT"
echo "--- 窗口/乱序/重传标记 ---" | tee -a "$OUT"
tshark -r "$PCAP" -n -Y "tcp.analysis.out_of_order || tcp.analysis.retransmission || tcp.analysis.window_update" 2>/dev/null | head -10 | tee -a "$OUT"
echo | tee -a "$OUT"

echo "=== 6) 双向 20%% 丢包下的重传（同一大文件） ===" | tee -a "$OUT"
PCAP2="$ROOT/实验五-丢包抓包.pcap"
rm -f "$PCAP2"
tcpdump -n -i tun144 -s 0 -w "$PCAP2" >/dev/null 2>&1 &
TPID=$!
sleep 1
timeout 200 $APP -Lu 0.2 -Ld 0.2 mirrors.tuna.tsinghua.edu.cn 80 <<'EOF' 2>&1 | tail -30 | tee -a "$OUT"
GET /ubuntu/dists/noble/Release HTTP/1.1
Host: mirrors.tuna.tsinghua.edu.cn
Connection: close

EOF
sleep 2
kill $TPID 2>/dev/null; wait $TPID 2>/dev/null
ls -l "$PCAP2" | tee -a "$OUT"
echo "--- 被 tshark 判定的重传条数 ---" | tee -a "$OUT"
tshark -r "$PCAP2" -n -Y "tcp.analysis.retransmission" 2>/dev/null | wc -l | tee -a "$OUT"
echo "--- 前 8 条重传 ---" | tee -a "$OUT"
tshark -r "$PCAP2" -n -Y "tcp.analysis.retransmission" 2>/dev/null | head -8 | tee -a "$OUT"
echo | tee -a "$OUT"
echo "=== 第二轮完成 ===" | tee -a "$OUT"
chown kk:kk "$OUT" "$PCAP" "$PCAP2" 2>/dev/null
exit 0
