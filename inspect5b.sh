#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "=== src 全部文件 ==="
find src -type f | sort
echo
echo "=== etc/tests.cmake 里的 check5/check6 目标 ==="
grep -n "check5\|check6\|net_interface\|router" etc/tests.cmake | head -20
echo
echo "=== CMakeLists 关键行 ==="
head -30 CMakeLists.txt
echo
echo "=== 与 check4 的差异（只看文件名） ==="
diff -rq src "/mnt/d/.a学习/计算机网络实验报告/课程设计/check4/src" 2>/dev/null | head -20
