# Check7 · 双机协议栈联调

[实验 PDF](check/check7.pdf) · [实验操作文档](docs/check-guide.md) · [项目总目录](https://github.com/WuKai-5/computer-network-checkpoints/tree/main)

本分支的仓库根目录是可独立配置和编译的工程。包括该关的完整源码、测试、构建配置和课程框架。

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target tcp_eth_udp fun_router --parallel 2
cmake --build build --target check6
python3 tools/check7-single-machine.py --apps-dir build/apps
```
