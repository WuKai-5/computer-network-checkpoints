# Check1 · 乱序子串重组

[回到总目录](https://github.com/WuKai-5/computer-network-checkpoints/tree/main)

输入包含子串的起始索引、字节内容和末段标志。同一段可能早到、晚到、重复到，或与现有数据只有部分重叠。输出只能交付从下一个期望索引开始的连续字节，并受 Check0 字节流的容量约束。

## 1. 维护哪些状态

- `first_unassembled_` 指向下一个应交付的流索引。
- `buffer_` 按起点保存不重叠的暂存片段。`bytes_pending_` 只数暂存而未交付的字节。
- `has_eof_` 和 `eof_index_` 记录流的结束位置，供连续前缀补齐后关闭输出。

入口在 [reassembler.cc](../src/reassembler.cc)，成员和接口在 [reassembler.hh](../src/reassembler.hh)。下游 `ByteStream` 来自 [Check0](../check0/)。

## 2. 一次插入的处理顺序

1. 如果输入带末段标志，先根据原始索引与长度记录结束位置。
2. 设下个待交付索引为 `N`，下游当前可写容量为 `C`。将数据裁剪到半开区间 `[N, N+C)`。早于 `N` 的部分已交付，右边界以外的部分暂不接收。
3. 用 `lower_bound` 找到可能重叠的段，先检查它之前的那一段。沿交集跳过已收到的部分，只把空缺范围写入暂存表。
4. 从暂存表首部尝试交付。只有首段起点等于 `N` 时才可交给字节流；每交付一段就更新 `N` 与暂存计数。已交付到 EOF 时关闭输出。

例：先收到 `[4,7)`，再收到 `[2,5)`，第二次只保存缺失的 `[2,4)`。后来收到 `[0,2)` 后即可连续交付 `[0,7)`。如果尚缺 `[0,2)`，读端的连续数据不会凭空增长。

## 3. 构建与验证

```bash
cd .
cmake -S . -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build --target check1
```

历史记录 18/18 通过。重点看 `reassembler_cap`、`reassembler_holes`、`reassembler_dup`、`reassembler_overlapping` 和 `reassembler_win`。检查失败时，把输入段、接收窗口和已暂存段写成同一条索引轴。暂存字节数异常通常来自重复计数，输出少字节常见于窗口端点裁剪错误，EOF 不出现则需检查末段位置与空洞是否都已处理。

逐字节标记也能表示数据是否已到，但按区间保存能跳过大片重复范围。代价是高度碎片化时会有更多表节点。速度测试的 Gbit/s 衡量内存处理，不能和公网链路速率横向比较。
