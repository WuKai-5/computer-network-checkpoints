#!/bin/bash
# 实验五 / checkpoint 4：准备 TUN 设备与 NAT（可重复执行）
set -u
DEV=tun144
NET=169.254.144.0/24
MARK=144

# 1) 清掉可能重复的 NAT 规则（有几条删几条）
while sudo iptables -t nat -C PREROUTING -s "$NET" -j CONNMARK --set-mark "$MARK" 2>/dev/null; do
  sudo iptables -t nat -D PREROUTING -s "$NET" -j CONNMARK --set-mark "$MARK"
done
while sudo iptables -t nat -C POSTROUTING -j MASQUERADE -m connmark --mark "$MARK" 2>/dev/null; do
  sudo iptables -t nat -D POSTROUTING -j MASQUERADE -m connmark --mark "$MARK"
done

# 2) 重建设备：先删后建，保证 owner 是当前用户（这样跑 tcp_ipv4 不用 sudo）
sudo ip tuntap del mode tun name "$DEV" 2>/dev/null
sudo ip tuntap add mode tun user "$USER" name "$DEV"
sudo ip addr add 169.254.144.1/24 dev "$DEV"
sudo ip link set dev "$DEV" up
sudo ip route replace "$NET" dev "$DEV" rto_min 10ms

# 3) NAT + 转发
sudo iptables -t nat -A PREROUTING -s "$NET" -j CONNMARK --set-mark "$MARK"
sudo iptables -t nat -A POSTROUTING -j MASQUERADE -m connmark --mark "$MARK"
sudo sh -c 'echo 1 > /proc/sys/net/ipv4/ip_forward'

echo "=== 当前状态 ==="
ip -br addr show "$DEV"
ip link show "$DEV" | head -1
echo "ip_forward=$(cat /proc/sys/net/ipv4/ip_forward)"
echo "PREROUTING 规则数=$(sudo iptables -t nat -S PREROUTING | grep -c 169.254.144)"
echo "POSTROUTING 规则数=$(sudo iptables -t nat -S POSTROUTING | grep -c connmark)"
