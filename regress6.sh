#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check6" || exit 1
echo "=== format ==="
CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target format 2>&1 | tail -5
echo "=== 重新编译 router ==="
CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target check6 -j 8 2>&1 | grep -Ei "error|Built target check6" | head
echo
echo "=== 全回归 ==="
for t in check0 check1 check2 check3 check5 check6; do
  out=$(CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target $t -j 8 2>&1 | tail -20)
  line=$(echo "$out" | grep -E "tests passed|tests failed" | tail -1)
  echo "$t -> $line"
done
