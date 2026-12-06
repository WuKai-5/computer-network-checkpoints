# Check4 · 实网互操作与网络测量

[实验 PDF](check/check4.pdf) · [实验操作文档](docs/check-guide.md) · [项目总目录](https://github.com/WuKai-5/computer-network-checkpoints/tree/main)

本分支的仓库根目录是可独立配置和编译的工程。包括该关的完整源码、测试、构建配置和课程框架。

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target check3
cmake --build build --target tcp_ipv4
```
