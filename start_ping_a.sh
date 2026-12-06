#!/bin/bash
OUT="/mnt/d/.a学习/计算机网络实验报告/课程设计/checkpoint4测量"
mkdir -p "$OUT"
cd "$OUT" || exit 1
setsid nohup ping -D -n -i 0.2 41.186.255.86 > data_rwanda.txt 2>&1 < /dev/null &
sleep 3
echo "启动检查："
head -3 data_rwanda.txt
echo "运行的 ping 进程："
pgrep -a ping | head -5
echo "输出目录：$OUT"
