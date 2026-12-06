#!/bin/bash
set -e
BASE="/mnt/d/.a学习/计算机网络实验报告/课程设计"
cd "$BASE/check7"
echo "=== 复制 check6 全部成果 ==="
cp -a "$BASE/check6/." "$BASE/check7/"
rm -rf build
echo "=== 复制后的提交 ==="
git log --oneline -1
echo "=== 合并 check7-startercode ==="
git fetch --all -q
git merge --no-commit --no-ff origin/check7-startercode 2>&1 | tail -12
echo
echo "=== 合并结果 ==="
git status --porcelain | grep -v '^??'
echo
echo "=== 新出现的文件 ==="
ls apps/endtoend.cc 2>&1
ls writeups/check7.md 2>&1
