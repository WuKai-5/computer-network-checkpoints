#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check6" || exit 1
echo "=== configure ==="
cmake -S . -B build/wsl -DCMAKE_BUILD_TYPE=Debug 2>&1 | tail -6
echo "=== build check6 ==="
CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target check6 -j 8 2>&1 | grep -Ei "error|warning: unused|Built target (learn|imp|router|check6)" | head -40
echo "=== build rc=$? ==="
ls -l build/wsl/tests/router 2>&1
