#!/bin/bash
cd "/mnt/d/.a学习/计算机网络实验报告/课程设计/check5" || exit 1
echo "########## helpers.hh 里的 parse 辅助 ##########"
grep -n -A12 "parse" util/helpers.hh | head -60
echo
echo "########## Parser 构造 / 用法示例 ##########"
grep -rn "Parser {" --include=*.cc --include=*.hh util/ src/ tests/ apps/ | head -10
grep -rn "parse<" --include=*.cc --include=*.hh util/ tests/ apps/ | head -10
echo
echo "########## ethernet_header.hh ##########"
cat util/ethernet_header.hh
