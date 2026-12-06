#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "=== 目录内容 ==="
ls
echo
echo "=== git 状态 ==="
git log --oneline -3 2>&1 | head -5
git status --porcelain 2>&1 | head -10
echo
echo "=== 是否有 check5 相关源文件 ==="
ls src/ | head -40
echo
echo "=== 现有 writeups / 文档 ==="
ls writeups/ 2>/dev/null
