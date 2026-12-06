#!/bin/bash
URL="https://mirrors.tuna.tsinghua.edu.cn/ubuntu/dists/noble/main/binary-amd64/Packages.gz"
echo -n "不带 UA:      "; curl -s -o /dev/null -w '%{http_code}\n' -A "" "$URL"
echo -n "带 curl UA:   "; curl -s -o /dev/null -w '%{http_code}\n' "$URL"
echo -n "带浏览器 UA:  "; curl -s -o /dev/null -w '%{http_code}\n' -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64)" "$URL"
echo -n "Release 不带 UA: "; curl -s -o /dev/null -w '%{http_code}\n' -A "" "https://mirrors.tuna.tsinghua.edu.cn/ubuntu/dists/noble/Release"
