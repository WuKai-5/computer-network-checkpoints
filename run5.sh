#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "=== check5（ctest -R '^net_interface|^no_skip'）==="
CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target check5 2>&1 | tail -8
echo
echo "=== 前几关回归 ==="
for t in check0 check1 check2 check3; do
  printf "%s: " "$t"
  CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target "$t" 2>&1 | grep -E "tests passed|failed|Total Test" | tail -1
done
