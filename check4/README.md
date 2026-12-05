# Check4 · 用户态 TCP 实网互操作

[回到总目录](../README.md)

这一关将 Check0–3 的协议栈接入真实 IPv4 网络。框架提供 `tcp_ipv4`、`tcp_native` 和 TUN 安装脚本。本关目录的 [analyze_ping.py](analyze_ping.py) 处理 ICMP 测量数据。

## 1. 构建并启用 TUN

从仓库根目录在 Ubuntu 执行：

```bash
sudo apt install iproute2 iptables tcpdump tshark
python3 prepare.py 4
cd .work/check4
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target tcp_ipv4 tcp_native
cmake --build build --target check3
test -c /dev/net/tun
ip link show tun144
```

本项目用 `check3` 运行本地回归，历史记录 37/37。若 `tun144` 不存在，在自己的实验 Ubuntu 上先记录当前转发设置，再启动框架脚本：

```bash
sysctl -n net.ipv4.ip_forward > .check4-forwarding-before
sudo bash scripts/tun.sh start 144
ip -br addr show tun144
```

已有的 `tun144` 应先确认用途，避免重复执行 start。`tcp_ipv4` 从 TUN 收发 IPv4，宿主 Linux 负责转发和 NAT。

## 2. 发送 HTTP 请求与验证关闭

```bash
mkdir -p runs
(printf 'GET /hello HTTP/1.1\r\nHost: cs144.keithw.org\r\nConnection: close\r\n\r\n'; sleep 15) \
  | timeout 120 ./build/apps/tcp_ipv4 cs144.keithw.org 80 \
  > runs/hello.http 2> runs/hello.log
head -12 runs/hello.http
tail -10 runs/hello.log
```

确认应用状态、应答正文与关闭日志三个层次。`TCP connection finished cleanly.` 表示连接收尾完成。HTTP 403 至少证明收到应用响应，仍需另外判断目标请求是否被拒绝。程序错误和公网情况应分开记录。

长响应可用实验中采用的 Ubuntu Release 路径；测试时分别使用默认无注入丢包和 `-Lu 0.1 -Ld 0.1`。先用同样的 URL 确认状态码和 `Content-Length`，再比较响应正文长度、连接结束情况。历史记录里两次收到的 HTTP 响应均为 255,296 字节，其中正文为 254,968 字节。地址、状态和内容可能随服务变化。

## 3. 抓包核对

在另一个 Ubuntu 终端进入同一个工程目录，先启动捕获，再发 HTTP 请求：

```bash
mkdir -p runs
sudo tcpdump -n -i tun144 -s 0 -w runs/transfer.pcap
```

传输完毕按 Ctrl+C 停止捕获，查看关键包与分析器标记的重传：

```bash
tshark -r runs/transfer.pcap -n -Y 'tcp.flags.syn == 1 || tcp.flags.fin == 1 || http'
tshark -r runs/transfer.pcap -n -Y 'tcp.analysis.retransmission' | wc -l
```

先对照 SYN、SYN-ACK 和 ACK，再查 HTTP 请求、响应及 FIN。重复序号与重传标记是同一个捕获点所见的线索。原 10% 注入丢包记录中分析器标记 290 条重传，不作为每次运行的固定指标。

## 4. 长时间 ICMP 测量

在仓库根目录从已允许访问的实验目标收集数据。下面提示填写目标 IPv4 或域名，设置的序号数对应约两小时。

```bash
sudo apt install iputils-ping python3-numpy python3-matplotlib fonts-noto-cjk
mkdir -p .work/check4-measure
read -r -p '测量目标: ' CHECK4_HOST
LC_ALL=C ping -D -n -i 0.2 -c 36000 -- "$CHECK4_HOST" | tee .work/check4-measure/ping.txt
python3 check4/analyze_ping.py .work/check4-measure/ping.txt "$CHECK4_HOST" .work/check4-measure/result
```

脚本生成 JSON、RTT 时间序列、经验分布、相邻 RTT 散点和连续收包/丢包相关图。与 ping 最后一行核对请求总数和应答数。报告中已有记录约 64–66 分钟，新运行达到两小时后才可更新这一时长。

## 5. 清理本次创建的 TUN

若本次由你启动了该接口，用框架脚本移除对应设备和 NAT 规则。确认当前没有其他任务依赖本次改变的 IPv4 转发设置，再恢复此前的值。

```bash
sudo bash scripts/tun.sh stop 144
sudo sysctl -w "net.ipv4.ip_forward=$(cat .check4-forwarding-before)"
```
