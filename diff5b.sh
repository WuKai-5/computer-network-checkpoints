#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "=== 与 startercode 原始桩代码的差异统计 ==="
git diff --stat origin/check5-startercode -- src/network_interface.hh src/network_interface.cc
echo
echo "=== network_interface.hh 的差异（只看增删行） ==="
git diff origin/check5-startercode -- src/network_interface.hh | grep -E "^[+-]" | grep -v "^[+-][+-]" | head -40
