# 计算机网络课程设计

每个 Check 都有独立分支。打开对应分支即可查看该关的完整工程、测试及编译说明。

| 关卡 | 实验内容 | 完整工程 | 实验 PDF |
| --- | --- | --- | --- |
| Check0 | HTTP 与有界字节流 | [工程](https://github.com/WuKai-5/computer-network-checkpoints/tree/check0) · [说明](https://github.com/WuKai-5/computer-network-checkpoints/blob/check0/CHECKPOINT.md) | [PDF](check/check0.pdf) |
| Check1 | 乱序子串重组 | [工程](https://github.com/WuKai-5/computer-network-checkpoints/tree/check1) · [说明](https://github.com/WuKai-5/computer-network-checkpoints/blob/check1/CHECKPOINT.md) | [PDF](check/check1.pdf) |
| Check2 | TCP 接收端与 32 位序号 | [工程](https://github.com/WuKai-5/computer-network-checkpoints/tree/check2) · [说明](https://github.com/WuKai-5/computer-network-checkpoints/blob/check2/CHECKPOINT.md) | [PDF](check/check2.pdf) |
| Check3 | TCP 发送端和超时重传 | [工程](https://github.com/WuKai-5/computer-network-checkpoints/tree/check3) · [说明](https://github.com/WuKai-5/computer-network-checkpoints/blob/check3/CHECKPOINT.md) | [PDF](check/check3.pdf) |
| Check4 | 实网互操作与网络测量 | [工程](https://github.com/WuKai-5/computer-network-checkpoints/tree/check4) · [说明](https://github.com/WuKai-5/computer-network-checkpoints/blob/check4/CHECKPOINT.md) | [PDF](check/check4.pdf) |
| Check5 | 以太网接口与 ARP | [工程](https://github.com/WuKai-5/computer-network-checkpoints/tree/check5) · [说明](https://github.com/WuKai-5/computer-network-checkpoints/blob/check5/CHECKPOINT.md) | [PDF](check/check5.pdf) |
| Check6 | IPv4 路由与最长前缀匹配 | [工程](https://github.com/WuKai-5/computer-network-checkpoints/tree/check6) · [说明](https://github.com/WuKai-5/computer-network-checkpoints/blob/check6/CHECKPOINT.md) | [PDF](check/check6.pdf) |
| Check7 | 双机协议栈联调 | [工程](https://github.com/WuKai-5/computer-network-checkpoints/tree/check7) · [说明](https://github.com/WuKai-5/computer-network-checkpoints/blob/check7/CHECKPOINT.md) | [PDF](check/check7.pdf) |

## 获取与构建

以下以 Check0 为例。Check4 和 Check7 的构建与运行命令见各自的说明。

```bash
git clone --branch check0 --single-branch https://github.com/WuKai-5/computer-network-checkpoints.git
cd computer-network-checkpoints
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target check0
```

网络实验框架来自 [Stanford CS144](https://github.com/CS144/imp)。
