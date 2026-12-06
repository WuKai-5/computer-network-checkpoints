#!/bin/bash
set -e
BASE="/mnt/d/.a学习/计算机网络实验报告/课程设计"
cd "$BASE/check6"
echo "=== 复制 check5 全部成果 ==="
cp -a "$BASE/check5/." "$BASE/check6/"
rm -rf build
echo "=== git 现状 ==="
git log --oneline -1
echo "=== 拉取最新远端 ==="
git fetch --all -q
echo "=== 合并 check6-startercode ==="
git merge --no-commit --no-ff origin/check6-startercode 2>&1 | tail -15
echo
echo "=== 合并后新增/修改 ==="
git status --porcelain | grep -v '^??' | head -20
