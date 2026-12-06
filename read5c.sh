#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "########## ipv4_datagram.hh ##########"
cat util/ipv4_datagram.hh 2>/dev/null || cat src/../util/ipv4_datagram.hh
echo
echo "########## arp_message.hh ##########"
cat util/arp_message.hh
echo
echo "########## ethernet_frame.hh ##########"
cat util/ethernet_frame.hh
