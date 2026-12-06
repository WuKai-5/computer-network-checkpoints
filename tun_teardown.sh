#!/bin/bash
# 实验五 / checkpoint 4：拆除 TUN 设备与 NAT（做完实验后收尾用）
set -u
DEV=tun144
NET=169.254.144.0/24
MARK=144

while sudo iptables -t nat -C PREROUTING -s "$NET" -j CONNMARK --set-mark "$MARK" 2>/dev/null; do
  sudo iptables -t nat -D PREROUTING -s "$NET" -j CONNMARK --set-mark "$MARK"
done
while sudo iptables -t nat -C POSTROUTING -j MASQUERADE -m connmark --mark "$MARK" 2>/dev/null; do
  sudo iptables -t nat -D POSTROUTING -j MASQUERADE -m connmark --mark "$MARK"
done

sudo ip tuntap del mode tun name "$DEV" 2>/dev/null

echo "清理完成："
echo "PREROUTING 规则数=$(sudo iptables -t nat -S PREROUTING | grep -c 169.254.144)"
echo "POSTROUTING 规则数=$(sudo iptables -t nat -S POSTROUTING | grep -c connmark)"
ip -br addr show "$DEV" 2>/dev/null || echo "$DEV 已删除"
