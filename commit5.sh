#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
git add src/network_interface.hh src/network_interface.cc
git status --short | head -10
git -c user.name="伍凯锴" -c user.email="wk@localhost" commit -q -m "实现 NetworkInterface：ARP 映射 30 秒过期、未决请求 5 秒重试并丢弃排队数据报、ARP 应答与 IPv4 收发；check5 3/3 通过（check0-3 回归全绿）"
git log --oneline -2
