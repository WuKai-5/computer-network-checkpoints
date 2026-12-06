#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check6" || exit 1
echo "=== 直接跑 router 测试 ==="
./build/wsl/tests/router 2>&1 | tail -25
echo "router 退出码=$?"
echo
echo "=== check6 目标（含 net_interface + no_skip）==="
CMAKE_BUILD_PARALLEL_LEVEL=8 cmake --build build/wsl --target check6 -j 8 2>&1 | grep -Ei "tests passed|tests failed|Expected|Failed|error" | head -20
