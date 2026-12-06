# Check0 · HTTP 请求与可靠字节流

[回到总目录](https://github.com/WuKai-5/computer-network-checkpoints/tree/main)

本关分为两部分：先用系统的 TCP 套接字理解 HTTP 的请求边界，再实现可在内存中独立测试的有界字节流。HTTP 程序依赖系统 TCP，字节流实现从 Check1 开始为自己的协议栈提供缓冲。

## 1. 手工取网页

在 Ubuntu 中安装 `netcat-openbsd`，给课程 HTTP 服务发一条请求：

```bash
printf 'GET /hello HTTP/1.1\r\nHost: cs144.keithw.org\r\nConnection: close\r\n\r\n' \
  | nc -w 10 cs144.keithw.org 80
```

请求行给出方法、路径与版本。`Host` 选择虚拟主机。末尾两个 CRLF 形成一个空行，服务端据此知道请求头已经结束。记录状态行和正文；已有记录曾得到 `HTTP/1.1 200 OK` 与 `Hello, CS144!`。当前结果取决于目标服务和网络。

## 2. 对照代码实现

| 文件 | 读代码时关注 |
| --- | --- |
| [webget.cc](../apps/webget.cc) | 用主机与路径构造请求，用 `write_all` 完成发送，从 socket 读到 EOF |
| [byte_stream.hh](../src/byte_stream.hh) | 写入总数、弹出总数、读偏移和关闭标记 |
| [byte_stream.cc](../src/byte_stream.cc) | 写入裁剪、非复制读取、延迟回收和结束条件 |

1. 容量约束作用在未消费字节上。用 `bytes_pushed - bytes_popped` 求出占用，用总容量减去占用求可写长度。
2. `push` 只接收放得下的前缀。`peek` 提供从读偏移开始的视图，`pop` 更新偏移与计数。不要在修改缓冲后继续使用旧视图。
3. `pop` 在已读前缀超过一定比例时一次搬移存留数据。这样小块消费时不用每次移动整段。
4. 写端关闭后拒绝新字节，读端仍能消费原有数据。写端关闭且缓冲为空才是 `is_finished()`。

例如容量 4 时写入 `abcdef`，缓冲留下 `abcd`。读出并弹出 `ab` 后剩余容量 2。此时写入 `ef`，读端应依次看到 `cdef`。

## 3. 构建、验证与排查

从仓库根目录执行：

```bash
cd .
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target webget
./build/apps/webget cs144.keithw.org /hello
cmake --build build --target check0
```

原 Check0 终端记录为 11/11 通过。公网不可用时，可单独运行 `cmake --build build --target check_byte_stream`，把内存行为与公网测试区分开。网页请求没有响应时先核对 DNS、80 端口和请求末尾的空行。字节流测试失败时，优先检查空缓冲、容量恰好用满、连续多次弹出、写端关闭但还有数据这四种情况。
