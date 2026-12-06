#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "=== 配置 ==="
cmake -S . -B build/wsl -DCMAKE_BUILD_TYPE=Debug 2>&1 | tail -5
echo "=== 编译 check5 相关目标 ==="
CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target net_interface 2>&1 | tail -25
