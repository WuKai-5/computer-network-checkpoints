#include "tcp_receiver.hh"

#include <cstdint>
#include <optional>

using namespace std;

void TCPReceiver::receive( TCPSenderMessage message )
{
  // 对方报错，或本方流已经出错：直接标记错误并丢弃本段。
  if ( message.RST ) {
    reader().set_error();
    return;
  }

  // 还没收到 SYN 时，ISN 未知，任何段都没法定位到字节流下标 → 丢弃。
  if ( not zero_point_.has_value() ) {
    if ( not message.SYN ) {
      return;
    }
    zero_point_ = message.seqno; // SYN 的 seqno 就是 ISN
  }

  // 把 32 位 seqno 还原成绝对序号。checkpoint 取「下一个期望的绝对序号」：
  // 已交付字节 first_unassembled 的绝对序号是 bytes_pushed + 1。
  const uint64_t checkpoint = writer().bytes_pushed() + 1;
  const uint64_t abs_seqno = message.seqno.unwrap( *zero_point_, checkpoint );

  // 绝对序号里：0 = SYN，k+1 = 字节流第 k 个字节，总字节数+1 = FIN。
  // 所以负载第一个字节的流下标 = abs_seqno - 1；若本段带 SYN，SYN 占一个序号，负载从 abs_seqno 开始。
  if ( abs_seqno == 0 and not message.SYN ) {
    return; // ISN 位置却标着「不是 SYN」→ 非法流下标，忽略
  }
  const uint64_t stream_index = abs_seqno - 1 + ( message.SYN ? 1 : 0 );

  // FIN 表示「本段负载结束处就是流的结尾」，交给重组器一起判定。
  reassembler_.insert( stream_index, message.payload, message.FIN );
}

TCPReceiverMessage TCPReceiver::send() const
{
  TCPReceiverMessage message {};

  // 流是否出错，直接反映在 RST 标志上。
  message.RST = reader().has_error();

  // 窗口大小 = 还能塞多少字节（已写入未读走的字节占容量，已经被扣掉了），上限 65535。
  const uint64_t window = writer().available_capacity();
  message.window_size = static_cast<uint16_t>( window > UINT16_MAX ? UINT16_MAX : window );

  if ( zero_point_.has_value() ) {
    // ackno = 下一个需要的绝对序号：已交付字节数 + 1（SYN 占位）；流已关闭时再 + 1（FIN 占位）。
    const uint64_t ack_abs = writer().bytes_pushed() + 1 + ( writer().is_closed() ? 1 : 0 );
    message.ackno = Wrap32::wrap( ack_abs, *zero_point_ );
  }

  return message;
}
