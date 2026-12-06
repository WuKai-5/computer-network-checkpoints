#!/bin/bash
set -u
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check4" || exit 1
HOST="mirrors.tuna.tsinghua.edu.cn"
PATHQ="/ubuntu/dists/noble/main/binary-amd64/Packages.gz"
REQ="GET ${PATHQ} HTTP/1.1\r\nHost: ${HOST}\r\nUser-Agent: curl/8.5.0\r\nConnection: close\r\n\r\n"
PCAP=/tmp/lab5_1mb.pcap
rm -f "$PCAP"

tcpdump -n -i tun144 -s 0 -Z root -w "$PCAP" 2>/tmp/tcpdump.log &
TP=$!
sleep 2
head -1 /tmp/tcpdump.log

T0=$(date +%s)
( printf "$REQ"; sleep 45 ) | timeout 220 ./build/wsl/apps/tcp_ipv4 "$HOST" 80 > /tmp/oneMB.txt 2>/tmp/oneMB.err
RC=$?
T1=$(date +%s)
sleep 2
kill -INT $TP 2>/dev/null
wait $TP 2>/dev/null

echo "退出码=$RC 耗时=$((T1-T0))s 总字节=$(wc -c < /tmp/oneMB.txt) pcap=$(ls -l "$PCAP" | awk '{print $5}')字节"
grep -E "finished cleanly|done\." /tmp/oneMB.err | tail -3
echo -n "总包数: "; tshark -r "$PCAP" -n 2>/dev/null | wc -l
echo -n "重传: "; tshark -r "$PCAP" -n -Y "tcp.analysis.retransmission" 2>/dev/null | wc -l
echo "=== 握手 ==="
tshark -r "$PCAP" -n -t r 2>/dev/null | head -4
echo "=== 挥手 ==="
tshark -r "$PCAP" -n -t r 2>/dev/null | tail -5
cp "$PCAP" "/mnt/d/.a学习/计算机网络实验报告/课程设计/实验五-1MB抓包.pcap"
echo "已复制到项目目录"
