#!/bin/bash
# check7 创意部分：把路由器串成 3 跳链（客户端路由器 -> 中间路由器 -> 服务端路由器）
# 客户端主机 192.168.0.50 --[192.168.0.0/16]-- 客户端路由器 10.1.0.1 --[10.1.0.0/24]--
# 中间路由器 10.1.0.2 / 10.2.0.1 --[10.2.0.0/24]-- 服务端路由器 10.2.0.2 --[172.16.0.0/12]-- 服务端主机
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check7" || exit 1
BIN=./build/wsl/apps

pkill -f "$BIN/tcp_eth_udp" 2>/dev/null
pkill -f "$BIN/fun_router" 2>/dev/null
sleep 0.5

# 客户端路由器
$BIN/fun_router \
  "interface:host_side:192.168.0.1:3011:127.0.0.1:3001" \
  "interface:mid_side:10.1.0.1:3013:127.0.0.1:4013" \
  "route:192.168.0.0:16:host_side" \
  "route:10.1.0.0:24:mid_side" \
  "route:10.2.0.0:24:mid_side:10.1.0.2" \
  "route:172.16.0.0:12:mid_side:10.1.0.2" \
  > /tmp/k1_cr.out 2> /tmp/k1_cr.err &

# 中间路由器（两条腿分别接客户端路由器和服务端路由器）
$BIN/fun_router \
  "interface:side_a:10.1.0.2:4013:127.0.0.1:3013" \
  "interface:side_b:10.2.0.1:4014:127.0.0.1:3023" \
  "route:10.1.0.0:24:side_a" \
  "route:10.2.0.0:24:side_b" \
  "route:192.168.0.0:16:side_a:10.1.0.1" \
  "route:172.16.0.0:12:side_b:10.2.0.2" \
  > /tmp/k1_mr.out 2> /tmp/k1_mr.err &

# 服务端路由器
$BIN/fun_router \
  "interface:host_side:172.16.0.1:3021:127.0.0.1:3000" \
  "interface:mid_side:10.2.0.2:3023:127.0.0.1:4014" \
  "route:172.16.0.0:12:host_side" \
  "route:10.2.0.0:24:mid_side" \
  "route:192.168.0.0:16:mid_side:10.2.0.1" \
  > /tmp/k1_sr.out 2> /tmp/k1_sr.err &

sleep 1

echo "########## 3 跳链：1 MB 文件传输 ##########"
[ -f /tmp/big.txt ] || dd if=/dev/urandom bs=1M count=1 of=/tmp/big.txt 2>/dev/null

timeout 240 $BIN/tcp_eth_udp server 3000 172.16.0.1 172.16.0.100:1234 \
  < /tmp/big.txt > /tmp/k1_srv.out 2> /tmp/k1_srv.err &
SRV=$!
sleep 1
timeout 240 $BIN/tcp_eth_udp client 3001 127.0.0.1:3011 192.168.0.1 192.168.0.50 172.16.0.100:1234 \
  < /dev/null > /tmp/k1-received.txt 2> /tmp/k1_cli.err &
CLI=$!

wait $CLI; echo "客户端退出码=$?"
wait $SRV; echo "服务端退出码=$?"

ls -l /tmp/big.txt /tmp/k1-received.txt
echo "--- sha256 ---"
sha256sum /tmp/big.txt /tmp/k1-received.txt

echo "--- 每跳看到的 TTL（取各路由器日志里第一帧去程）---"
for f in /tmp/k1_cr.err /tmp/k1_mr.err /tmp/k1_sr.err; do
  echo "$f: $(grep -o 'ttl=[0-9]*' $f | head -2 | tr '\n' ' ')"
done

pkill -f "$BIN/tcp_eth_udp" 2>/dev/null
pkill -f "$BIN/fun_router" 2>/dev/null
