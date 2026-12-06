#!/bin/bash
# checkpoint 4 第三轮：保持 stdin 打开，验证完整大文件传输 + 丢包重传
set -u
ROOT="/mnt/d/.a学习/计算机网络实验报告/课程设计"
cd "$ROOT/check4" || exit 1
OUT="$ROOT/实验五-互操作记录.txt"
APP=./build/wsl/apps/tcp_ipv4
HOST=mirrors.tuna.tsinghua.edu.cn
REQ='GET /ubuntu/dists/noble/Release HTTP/1.1\r\nHost: mirrors.tuna.tsinghua.edu.cn\r\nConnection: close\r\n\r\n'

echo | tee -a "$OUT"
echo "=== 7) 完整大文件（保持 stdin 打开，无丢包） ===" | tee -a "$OUT"
PCAP="$ROOT/实验五-大文件抓包.pcap"
rm -f "$PCAP"
tcpdump -n -i tun144 -s 0 -w "$PCAP" >/dev/null 2>&1 &
TPID=$!
sleep 1
( printf "$REQ"; sleep 15 ) | timeout 120 $APP "$HOST" 80 > /tmp/big_body.txt 2>/tmp/big_err.txt
RC=$?
sleep 2
kill $TPID 2>/dev/null; wait $TPID 2>/dev/null
echo "exit=$RC 收到字节(含响应头)=$(wc -c < /tmp/big_body.txt)" | tee -a "$OUT"
echo "--- 响应头 ---" | tee -a "$OUT"
head -12 /tmp/big_body.txt | tee -a "$OUT"
echo "--- 末尾 3 行 ---" | tee -a "$OUT"
tail -3 /tmp/big_body.txt | tee -a "$OUT"
echo "--- 程序日志 ---" | tee -a "$OUT"
grep -v "^DEBUG: .*segment" /tmp/big_err.txt | tail -6 | tee -a "$OUT"
ls -l "$PCAP" | tee -a "$OUT"
tshark -r "$PCAP" -n -q -z io,stat,0 2>/dev/null | tail -6 | tee -a "$OUT"
echo | tee -a "$OUT"

echo "=== 8) 双向 10%% 丢包下的完整传输（重传统计） ===" | tee -a "$OUT"
PCAP2="$ROOT/实验五-丢包抓包.pcap"
rm -f "$PCAP2"
tcpdump -n -i tun144 -s 0 -w "$PCAP2" >/dev/null 2>&1 &
TPID=$!
sleep 1
( printf "$REQ"; sleep 15 ) | timeout 180 $APP -Lu 0.1 -Ld 0.1 "$HOST" 80 > /tmp/loss_body.txt 2>/tmp/loss_err.txt
RC=$?
sleep 2
kill $TPID 2>/dev/null; wait $TPID 2>/dev/null
echo "exit=$RC 收到字节(含响应头)=$(wc -c < /tmp/loss_body.txt)" | tee -a "$OUT"
echo "--- 程序日志 ---" | tee -a "$OUT"
grep -v "^DEBUG: .*segment" /tmp/loss_err.txt | tail -6 | tee -a "$OUT"
ls -l "$PCAP2" | tee -a "$OUT"
echo "--- tshark 判定的重传条数 ---" | tee -a "$OUT"
tshark -r "$PCAP2" -n -Y "tcp.analysis.retransmission" 2>/dev/null | wc -l | tee -a "$OUT"
echo | tee -a "$OUT"
echo "=== 第三轮完成 ===" | tee -a "$OUT"
chown kk:kk "$OUT" "$PCAP" "$PCAP2" 2>/dev/null
exit 0
