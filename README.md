# 计算机网络课程设计 · Check0–Check7

每关的 README 说明实验目标、实现步骤、运行方法、验收标准和排查思路。该关新增或修改的实现和辅助脚本放在同一目录。构建工程由课程的固定 starter commit 与这些实现文件组合而成。

| 关卡 | 内容 | 已有验证记录 |
| --- | --- | --- |
| [Check0](check0/) | HTTP 与有容量上限的字节流 | 11/11 |
| [Check1](check1/) | 乱序子串重组 | 18/18 |
| [Check2](check2/) | 32 位序号与 TCP 接收端 | 30/30 |
| [Check3](check3/) | TCP 发送端与超时重传 | 37/37 |
| [Check4](check4/) | 用户态 TCP、TUN、抓包及 ICMP 测量 | 本地回归 37/37，另有实网测试 |
| [Check5](check5/) | 以太网封帧、ARP 与网络接口 | 3/3 |
| [Check6](check6/) | IPv4 路由器与最长前缀匹配 | 4/4 |
| [Check7](check7/) | 双端协议栈与路由器联调 | 单机通过，同实现双机双向验证通过 |

## 一次配置，按关构建

在 **Ubuntu 终端**中操作。原实验使用 Ubuntu 24.04、GCC 13 和 CMake 3.28。

```bash
sudo apt update
sudo apt install git python3 build-essential cmake
git clone https://github.com/WuKai-5/computer-network-checkpoints.git
cd computer-network-checkpoints
python3 prepare.py 0
cd .work/check0
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target check0
```

将示例里的关卡编号替换为需要的编号。Check4 和 Check7 的手工验证命令写在各自文档里。每个 `.work/checkN` 是独立工程。准备脚本会拒绝覆盖已存在的工程目录。可用 `python3 prepare.py N --output 新目录` 生成另一份。

框架、应用入口和测试程序来自 [Stanford CS144 starter repository](https://github.com/CS144/imp)。`prepare.py` 固定对应的 starter commit，并应用截至该关的实现文件。表中结果为历史记录，重新运行时以本机输出为准。
