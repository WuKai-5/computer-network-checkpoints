#!/bin/bash
urls=(
  "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/ls-lR.gz"
  "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/dists/noble/main/binary-amd64/Packages.gz"
  "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/dists/noble/universe/binary-amd64/Packages.gz"
  "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/dists/noble/main/binary-amd64/Packages.xz"
)
for u in "${urls[@]}"; do
  sz=$(curl -sI -L "$u" | tr -d '\r' | grep -i '^content-length:' | tail -1 | cut -d' ' -f2)
  printf "%-12s %s\n" "${sz:-未知}" "$u"
done
