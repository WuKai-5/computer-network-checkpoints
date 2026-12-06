#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "=== 提交 c2a636d 改动的文件与行数 ==="
git show --stat --oneline c2a636d | head -12
echo
echo "=== 我在 network_interface.hh 里新增的私有成员（第 60 行之后） ==="
git show c2a636d:src/network_interface.hh | sed -n '55,105p'
echo
echo "=== network_interface.cc 的函数清单 ==="
grep -n "^void NetworkInterface::\|^NetworkInterface::" src/network_interface.cc
