#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
for t in check0 check1 check2 check3 check5; do
  line=$(CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target "$t" 2>&1 | grep -E "^[0-9]+% tests passed" | tail -1)
  printf "%-8s %s\n" "$t" "${line:-（未取得汇总行）}"
done
