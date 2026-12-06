#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "=== 合并 check5-startercode ==="
git merge --no-commit --no-ff origin/check5-startercode 2>&1 | tail -20
echo
echo "=== 合并后 src 里新增文件 ==="
git status --porcelain 2>&1 | head -30
