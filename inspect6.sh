#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check6" || exit 1
echo "=== 目录 ==="
ls
echo
echo "=== git ==="
git log --oneline -2 2>&1 | head -3
git status --porcelain 2>&1 | head -5
echo
echo "=== src ==="
find src -type f | sort
echo
echo "=== 是否有 router 源文件 ==="
ls -l src/router.hh src/router.cc 2>&1
