# Check7 · 协议栈与双路由器联调

[回到总目录](../README.md)

课程框架提供 `tcp_eth_udp` 主机程序和 `fun_router` 路由器程序。本目录包含 [单机验证脚本](check7-single-machine.py)、[双机测试脚本](group7.py) 和 [Windows UDP 转发脚本](start-check7-relay.ps1)。

## 1. 先构建并跑完单机

从仓库根目录在 Ubuntu 执行：

```bash
python3 prepare.py 7
cmake -S .work/check7 -B .work/check7/build -DCMAKE_BUILD_TYPE=Debug
cmake --build .work/check7/build --target tcp_eth_udp fun_router --parallel 2
cmake --build .work/check7/build --target check6
python3 check7/check7-single-machine.py --apps-dir .work/check7/build/apps
```

若 GCC 13 将 `fun_router.cc` 的 `dangling-reference` 诊断升级为错误，重新配置同一构建目录时增加 `-DCMAKE_CXX_FLAGS=-Wno-error=dangling-reference`。单机脚本启动两台虚拟主机和两台虚拟路由器，检查双方的短消息、退出状态和正常关闭，然后校验一份 1 MiB 文件。结果目录由 `SOLO_LOGS=` 打印。

## 2. 准备两端链路

| 角色 | 虚拟主机 | 路由器主机侧 | 路由器互联侧 |
| --- | --- | --- | --- |
| 客户端 | `192.168.0.50` | `192.168.0.1` | `10.0.0.192`，UDP 3012 |
| 服务端 | `172.16.0.100` | `172.16.0.1` | `10.0.0.172`，UDP 3022 |

虚拟地址由应用配置，终端参数要填对方可达的 **真实 IPv4**。两边都使用 Windows 和 WSL NAT 时，在两个管理员 PowerShell 分别进入仓库根目录，填对方的 Windows IPv4：

```powershell
$peer = Read-Host '请输入对方 Windows IPv4'
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\check7\start-check7-relay.ps1 -PeerIP $peer -Distro Ubuntu-24.04
```

双方看到 `UDP_PORT_3012=READY`、`UDP_PORT_3022=READY` 和 `PEER_WINDOWS_UDP=READY` 后才开始 TCP 测试。转发将允许的对端 UDP 原样送进本机 WSL。系统可直达对方 UDP 端口的原生 Linux 环境不需要这个 Windows 转发层。

## 3. 交换消息与文件

两边都在自己的 Ubuntu 仓库根目录执行。先启动服务端：

```bash
read -r -p '客户端真实 IPv4: ' PEER_IP
python3 check7/group7.py server chat "$PEER_IP" --apps-dir .work/check7/build/apps
```

另一端启动客户端：

```bash
read -r -p '服务端真实 IPv4: ' PEER_IP
python3 check7/group7.py client chat "$PEER_IP" --apps-dir .work/check7/build/apps
```

服务端应收到 `hello-from-client`，客户端应收到 `hello-from-server`。两端的主机日志均应表明正常关闭。再启动一轮文件测试：

```bash
# 服务端，PEER_IP 仍指客户端
python3 check7/group7.py server file "$PEER_IP" --apps-dir .work/check7/build/apps
```

```bash
# 客户端，PEER_IP 仍指服务端
read -r -p '粘贴本轮服务端输出的 SHA-256: ' CHECK7_SHA
python3 check7/group7.py client file "$PEER_IP" --apps-dir .work/check7/build/apps --sha256 "$CHECK7_SHA"
```

客户端应收到 1,048,576 字节，哈希与服务端一致。交换两台电脑的角色，重复短消息和文件测试。脚本把每轮日志和收发文件放入输出提示的临时目录，本地留存可用于对照。

## 4. 排查与清理

| 现象 | 先查什么 |
| --- | --- |
| Windows 探测未 READY | 真实 IPv4、两机能否互访、Windows 端口占用和转发窗口状态 |
| Windows READY，虚拟连接仍超时 | 双方角色是否相反、主机及路由器参数、双方 `router.log` 中的 ARP 请求和回复 |
| 传收到一部分或 SHA-256 不一致 | 比较文件长度、是否拿错本轮散列值、两端 `host.log` 是否正常结束 |

完成后在双方 Windows 转发窗口按 Ctrl+C。正常退出会移除该脚本创建的入站规则。若窗口异常关闭，可在同目录的管理员 PowerShell 再运行脚本并加 `-CleanupOnly`。

已有实验记录验证了同一份实现跨双机交换短消息、互换角色、双向各发送 1 MiB 文件并正常关闭。两份独立实现之间的互操作仍待验证。与同学复测独立实现时，两边分别用自己的框架和实现构建，再共用联调参数。
