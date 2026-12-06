#!/bin/bash
OUT="/mnt/d/.a学习/计算机网络实验报告/课程设计/checkpoint4测量"
cd "$OUT" || exit 1
setsid nohup ping -D -n -i 0.2 8.8.8.8 > data_google.txt 2>&1 < /dev/null &
sleep 3
head -3 data_google.txt
pgrep -a ping
