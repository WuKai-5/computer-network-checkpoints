#!/bin/bash
# check7 单人验证：一台机器上跑 4 个进程（客户端 host + 客户端 router + 服务端 router + 服务端 host）
# 全部通过 127.0.0.1 的不同 UDP 端口互联，模拟 check7 图里的拓扑
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check7" || exit 1
BIN=./build/wsl/apps

cleanup() {
  pkill -f "$BIN/tcp_eth_udp" 2>/dev/null
  pkill -f "$BIN/fun_router" 2>/dev/null
  sleep 0.5
}

start_routers() {
  # 客户端路由器：host_side 192.168.0.1 <-> 客户端 host(3001)；internet_side 10.0.0.192 <-> 服务端路由器(3022)
  $BIN/fun_router \
    "interface:host_side:192.168.0.1:3011:127.0.0.1:3001" \
    "interface:internet_side:10.0.0.192:3012:127.0.0.1:3022" \
    "route:192.168.0.0:16:host_side" \
    "route:10.0.0.0:8:internet_side" \
    "route:172.16.0.0:12:internet_side:10.0.0.172" \
    > /tmp/cr.out 2> /tmp/cr.err &
  # 服务端路由器：host_side 172.16.0.1 <-> 服务端 host(3000)；internet_side 10.0.0.172 <-> 客户端路由器(3012)
  $BIN/fun_router \
    "interface:host_side:172.16.0.1:3021:127.0.0.1:3000" \
    "interface:internet_side:10.0.0.172:3022:127.0.0.1:3012" \
    "route:172.16.0.0:12:host_side" \
    "route:10.0.0.0:8:internet_side" \
    "route:192.168.0.0:16:internet_side:10.0.0.192" \
    > /tmp/sr.out 2> /tmp/sr.err &
  sleep 1
}

echo "########## 测试 1：握手 + 双向各发一句话 ##########"
cleanup
start_routers

# 服务端先起，等客户端连进来
( printf 'hello-from-server\n'; sleep 10 ) | timeout 60 $BIN/tcp_eth_udp server 3000 172.16.0.1 172.16.0.100:1234 \
  > /tmp/c1_srv.out 2> /tmp/c1_srv.err &
SRV=$!
sleep 1
( printf 'hello-from-client\n'; sleep 10 ) | timeout 60 $BIN/tcp_eth_udp client 3001 127.0.0.1:3011 192.168.0.1 192.168.0.50 172.16.0.100:1234 \
  > /tmp/c1_cli.out 2> /tmp/c1_cli.err &
CLI=$!

wait $CLI; echo "客户端退出码=$?"
wait $SRV; echo "服务端退出码=$?"

echo "--- 客户端收到的内容 ---"; cat /tmp/c1_cli.out
echo "--- 服务端收到的内容 ---"; cat /tmp/c1_srv.out
echo "--- 客户端关键日志 ---"; grep -E "Connecting|Successfully|connected" /tmp/c1_cli.err | head -5
echo "--- 服务端关键日志 ---"; grep -E "Listening|New connection" /tmp/c1_srv.err | head -5

echo
echo "########## 测试 2：1 MB 文件传输 ##########"
cleanup
[ -f /tmp/big.txt ] || dd if=/dev/urandom bs=1M count=1 of=/tmp/big.txt 2>/dev/null
start_routers

timeout 180 $BIN/tcp_eth_udp server 3000 172.16.0.1 172.16.0.100:1234 \
  < /tmp/big.txt > /tmp/c2_srv.out 2> /tmp/c2_srv.err &
SRV=$!
sleep 1
timeout 180 $BIN/tcp_eth_udp client 3001 127.0.0.1:3011 192.168.0.1 192.168.0.50 172.16.0.100:1234 \
  < /dev/null > /tmp/big-received.txt 2> /tmp/c2_cli.err &
CLI=$!

wait $CLI; echo "客户端退出码=$?"
wait $SRV; echo "服务端退出码=$?"

echo "--- 文件大小 ---"
ls -l /tmp/big.txt /tmp/big-received.txt
echo "--- sha256 ---"
sha256sum /tmp/big.txt /tmp/big-received.txt

cleanup
echo "=== 路由器日志里的错误 ==="
grep -iE "error|exception|throw" /tmp/cr.err /tmp/sr.err | head -5
