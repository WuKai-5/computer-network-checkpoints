#!/bin/bash
OUT="/mnt/d/.a学习/计算机网络实验报告/课程设计/checkpoint4测量"
cd "$OUT" || exit 1
echo "=== 先探一下 172.20.10.3 是否可达 ==="
ping -c 5 -i 0.2 -n -W 2 172.20.10.3 2>&1 | tail -3
echo "=== 路由追踪（同网段大概率只有一跳）==="
command -v traceroute >/dev/null && traceroute -I -n -m 10 -q 2 172.20.10.3 2>&1 | tee traceroute_peer.txt | tail -6
echo "=== 启动 1 小时采集 ==="
setsid nohup ping -D -n -i 0.2 172.20.10.3 > data_peer.txt 2>&1 < /dev/null &
sleep 3
head -3 data_peer.txt
pgrep -a ping
