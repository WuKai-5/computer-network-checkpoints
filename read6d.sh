#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check6" || exit 1
echo "########## send_datagram 签名 ##########"
grep -n "send_datagram\|datagrams_received" -A3 src/network_interface.hh | head -40
echo
echo "########## equal() 定义 ##########"
grep -n "bool equal\|inline bool equal" -A12 tests/network_interface_test_harness.hh
