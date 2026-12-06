#!/bin/bash
# 分析 实验五-大文件抓包.pcap
set -u
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计" || exit 1
P="实验五-大文件抓包.pcap"
SRV=101.6.15.130
CLI=169.254.144.9

echo "=== 全部 TCP 报文（src seq len ack win flags）导出 ==="
tshark -r "$P" -n -Y tcp \
  -T fields -e frame.number -e ip.src -e tcp.seq -e tcp.len -e tcp.ack -e tcp.window_size_value -e tcp.flags.str \
  > /tmp/pkts.txt 2>/dev/null
wc -l /tmp/pkts.txt

echo
echo "=== 服务器（$SRV）数据段：数量、Seq 范围 ==="
awk -v s="$SRV" '$2==s && $4>0 {n++; if($3+$4>max) max=$3+$4; if(min==""||$3<min) min=$3} END{print "数据段数="n, "首Seq="min, "尾Seq(含)="max-1, "总字节="max-min}' /tmp/pkts.txt

echo
echo "=== 我们（$CLI）发出的 ACK：最大值、窗口范围 ==="
awk -v c="$CLI" '$2==c && $5!="" {if($5+0>amax) amax=$5; if(wmin==""||$6<wmin) wmin=$6; if($6>wmax) wmax=$6} END{print "最大ACK="amax, "窗口最小="wmin, "窗口最大="wmax}' /tmp/pkts.txt

echo
echo "=== 服务器数据段 Seq 覆盖情况（前 40 段） ==="
awk -v s="$SRV" '$2==s && $4>0 {print $1, $3, $4}' /tmp/pkts.txt | head -40

echo
echo "=== 服务器数据段的序号缺口（检测漏抓/乱序） ==="
awk -v s="$SRV" '$2==s && $4>0 {if(prev!=="" && $3!=prev) print "期望 "prev" 实到 "$3" (帧 "$1")"; prev=$3+$4}' /tmp/pkts.txt | head -20

echo
echo "=== HTTP 响应头（重生） ==="
tshark -r "$P" -n -Y http -T fields -e http.response.line 2>/dev/null | head -12
tshark -r "$P" -n -Y "http.response" 2>/dev/null | head -3
