#!/bin/bash
set -e
BASE="/mnt/d/.a学习/计算机网络实验报告/课程设计"
cd "$BASE/check5"
echo "=== 1. 从 check4 复制全部成果（含 .git）==="
cp -a "$BASE/check4/." "$BASE/check5/"
echo "=== 2. 清理构建目录 ==="
rm -rf build
echo "=== 3. 当前 git 状态 ==="
git log --oneline -2
echo "=== 4. 可用的 startercode 分支 ==="
git branch -r | grep check5 || echo "没有 check5 分支"
