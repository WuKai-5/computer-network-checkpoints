# Check2 · 序号映射与 TCP 接收端

[回到总目录](https://github.com/WuKai-5/computer-network-checkpoints/tree/main)

接收端把 TCP 报文的 32 位序号映射到 Check1 的流索引，交付负载，然后计算累计确认号和接收窗口。`SYN`、`FIN` 分别占一个 TCP 序号，不产生应用字节。

## 1. 序号转换

[wrapping_integers.cc](../src/wrapping_integers.cc) 定义两种转换：

- `wrap(n, ISN)` 把绝对序号加到初始序号上，对 2³² 取模。
- `unwrap(ISN, checkpoint)` 先算模 2³² 的相对偏移，在参考点所在周期取候选值，再比较向前或向后一个周期是否更接近。绝对序号必须非负。

例如 `ISN = 0xfffffffc` 时，绝对序号 4 在报文中是 `0x00000000`，绝对序号 5 是 `0x00000001`。反解时使用当前连续前缀进度，不能直接按两个无符号网络序号比较先后。

## 2. 收段与生成 ACK

1. 在 [tcp_receiver.cc](../src/tcp_receiver.cc) 的 `receive` 中检查 `RST`，并把错误状态交给流。没收到 `SYN` 时还不能定位普通负载。
2. 第一次收到 `SYN` 时记住 ISN。以 `bytes_pushed()+1` 为反解参考。一个普通段的首字节流索引为绝对序号减 1；带 `SYN` 的段再加 1。
3. 调用重组器插入负载。遇到 `FIN` 时同时传入末段标志。乱序到达的 FIN 可以先记录，等前面的所有数据齐了再关闭输出。
4. 在 `send` 中，若已建立 ISN，确认绝对序号为 `1 + 已连续交付数据字节数 + 已确认 FIN 的占位`。公布窗口取写端可用容量，并限制为 16 位最大值 65535。

推算例：SYN 后连续重组了 5 字节，ACK 所指的绝对序号为 6。若接着收到并完成 FIN，ACK 再推进到 7。跳过空洞的负载仍在暂存表内，不能使 ACK 越过空洞。

## 3. 构建与验收

```bash
cd .
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target check2
```

历史记录 30/30 通过。序号测试看 `wrapping_integers_*`，接收窗口与乱序看 `recv_window`、`recv_reorder`，结束条件看 `recv_close`。ACK 差一个位置时，按 `SYN`、负载、`FIN` 三部分分别数。回绕测试失败时，记录参考点、模偏移和候选周期，不直接使用网络序号的大小作结论。
