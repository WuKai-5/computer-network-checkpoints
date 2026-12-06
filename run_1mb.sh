#!/bin/bash
set -u
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check4" || exit 1
URL="https://mirrors.tuna.tsinghua.edu.cn/ubuntu/dists/noble/main/binary-amd64/Packages.gz"
HOST="mirrors.tuna.tsinghua.edu.cn"
PATHQ="/ubuntu/dists/noble/main/binary-amd64/Packages.gz"
REQ="GET ${PATHQ} HTTP/1.1\r\nHost: ${HOST}\r\nUser-Agent: curl/8.5.0\r\nConnection: close\r\n\r\n"

echo "=== 1. 启动抓包 ==="
tcpdump -n -i tun144 -s 0 -w /tmp/lab5_1mb.pcap 2>/tmp/tcpdump.log &
TCPDUMP_PID=$!
sleep 2
head -2 /tmp/tcpdump.log

echo "=== 2. 用自建协议栈下载 1.7MB 文件 ==="
T0=$(date +%s)
( printf "$REQ"; sleep 45 ) | timeout 220 ./build/wsl/apps/tcp_ipv4 "$HOST" 80 > /tmp/oneMB.txt 2>/tmp/oneMB.err
RC=$?
T1=$(date +%s)
echo "退出码=$RC 耗时=$((T1-T0))s 收到总字节=$(wc -c < /tmp/oneMB.txt)"

echo "=== 3. 停止抓包 ==="
kill $TCPDUMP_PID 2>/dev/null
wait $TCPDUMP_PID 2>/dev/null
tail -3 /tmp/tcpdump.log

echo "=== 4. 收尾日志 ==="
grep -E "finished cleanly|finished uncleanly|TCP connection finished|done\." /tmp/oneMB.err | tail -5

echo "=== 5. 正文校验 ==="
curl -s -o /tmp/ref_Packages.gz "$URL"
python3 - <<'PY'
import hashlib
data = open("/tmp/oneMB.txt","rb").read()
idx = data.find(b"\r\n\r\n")
body = data[idx+4:]
open("/tmp/our_Packages.gz","wb").write(body)
ref = open("/tmp/ref_Packages.gz","rb").read()
print("响应头长度 =", idx+4)
print("正文长度(我们) =", len(body), "  curl =", len(ref))
print("MD5(我们) =", hashlib.md5(body).hexdigest())
print("MD5(curl) =", hashlib.md5(ref).hexdigest())
print("结论:", "逐字节一致 ✔" if body == ref else "不一致 ✘")
PY
gzip -t /tmp/our_Packages.gz && echo "gzip 完整性检查: 通过 ✔"

echo "=== 6. 抓包统计 ==="
echo -n "总包数: "; tshark -r /tmp/lab5_1mb.pcap -n 2>/dev/null | wc -l
echo -n "重传包数: "; tshark -r /tmp/lab5_1mb.pcap -n -Y "tcp.analysis.retransmission" 2>/dev/null | wc -l
echo "首尾包:"
tshark -r /tmp/lab5_1mb.pcap -n -t r 2>/dev/null | head -3
tshark -r /tmp/lab5_1mb.pcap -n -t r 2>/dev/null | tail -3
