# Check5 · ARP 与以太网接口

[回到总目录](https://github.com/WuKai-5/computer-network-checkpoints/tree/main)

`NetworkInterface` 把 IPv4 数据报交给链路，同一链路上的下一跳由 MAC 地址标识。选下一跳是路由层的工作，查这一跳的 MAC 是网络接口的工作。

## 1. 实现发送路径

在 [network_interface.cc](../src/network_interface.cc) 的 `send_datagram` 中按下一跳 IPv4 查缓存。命中有效项时，封装 IPv4 以太网帧并使用本接口的 MAC 作源地址。未命中时，通过广播请求目标的 MAC，同时把数据报排进该 IP 的待发队列。

同一个 IP 有未决请求时只追加待发数据报。5 秒后本轮解析超时，当前实现释放对应队列；若此后有新数据报，再按首次未命中的路径发请求。不同下一跳分别维护自己的等待状态。

## 2. 实现接收、学习和计时

1. 过滤不属于本机或广播的帧。对于 IPv4，只接受目的为本机 MAC 的有效帧，并把解码出的数据报交给上层。
2. 解析 ARP 请求和应答，从合法消息的发送方字段学习 IP 到 MAC 的映射。若请求询问本接口 IP，先发送 ARP 回复。
3. 学到映射时提取并发送该 IP 的待发报文，随后清除未决状态。重复收到合法映射会刷新有效期。
4. `tick` 推进虚拟毫秒时间。30 秒的映射生命周期和 5 秒的未决请求生命周期互相独立，其状态分别定义在 [network_interface.hh](../src/network_interface.hh)。

典型观察顺序为“第一次提交 IP 数据报 → 观察到广播 ARP、暂未发 IPv4 → 收到回复 → 观察到排队的 IPv4 帧发出”。如果之后再次向同一下一跳发包，应在映射仍有效时直接封帧。

## 3. 构建与验收

```bash
cd .
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target check5
```

历史记录 3/3 通过，包含编译检测、接口用例和防跳过检查。抓到大量相同 ARP 请求时检查是否复用未决状态。学习后仍没有 IPv4 帧时对照缓存键与队列键是否都使用下一跳 IP；刚好在超时边界失败时核对时间比较符。
