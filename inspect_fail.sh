#!/bin/bash
P="$HOME/lab5_loss.pcap"
ls -l "$P" || exit 1
echo "=== 总包数 ==="
tshark -r "$P" -n 2>/dev/null | wc -l
echo "=== 最后 12 个包 ==="
tshark -r "$P" -n -t r 2>/dev/null | tail -12
echo "=== 标志统计 ==="
echo -n "RST 包数: "; tshark -r "$P" -n -Y "tcp.flags.reset==1" 2>/dev/null | wc -l
echo -n "FIN 包数: "; tshark -r "$P" -n -Y "tcp.flags.fin==1" 2>/dev/null | wc -l
echo "=== 我方(上行)最后 5 个包 ==="
tshark -r "$P" -n -t r -Y "ip.src==169.254.144.9" 2>/dev/null | tail -5
echo "=== 服务器(下行)最后 5 个包 ==="
tshark -r "$P" -n -t r -Y "ip.src==101.6.15.130" 2>/dev/null | tail -5
