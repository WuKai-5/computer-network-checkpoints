#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check6" || exit 1
echo "########## util/ipv4_header.hh ##########"
cat util/ipv4_header.hh
echo
echo "########## tests/router.cc（前 220 行）##########"
sed -n '1,220p' tests/router.cc
