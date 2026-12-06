#pragma once

#include "byte_stream.hh"
#include "tcp_receiver_message.hh"
#include "tcp_sender_message.hh"

#include <cstdint>
#include <deque>
#include <functional>

class TCPSender
{
public:
  /* Construct TCP sender with given default Retransmission Timeout and possible ISN */
  TCPSender( ByteStream&& input, Wrap32 isn, uint64_t initial_RTO_ms )
    : input_( std::move( input ) ), isn_( isn ), initial_RTO_ms_( initial_RTO_ms ), rto_ms_( initial_RTO_ms )
  {}

  /* Generate an empty TCPSenderMessage */
  TCPSenderMessage make_empty_message() const;

  /* Receive and process a TCPReceiverMessage from the peer's receiver */
  void receive( const TCPReceiverMessage& msg );

  /* Type of the `transmit` function that the push and tick methods can use to send messages */
  using TransmitFunction = std::function<void( const TCPSenderMessage& )>;

  /* Push bytes from the outbound stream */
  void push( const TransmitFunction& transmit );

  /* Time has passed by the given # of milliseconds since the last time the tick() method was called */
  void tick( uint64_t ms_since_last_tick, const TransmitFunction& transmit );

  // Accessors
  uint64_t sequence_numbers_in_flight() const;  // How many sequence numbers are outstanding?
  uint64_t consecutive_retransmissions() const; // How many consecutive retransmissions have happened?
  const Writer& writer() const { return input_.writer(); }
  const Reader& reader() const { return input_.reader(); }
  Writer& writer() { return input_.writer(); }

private:
  Reader& reader() { return input_.reader(); }

  ByteStream input_;
  Wrap32 isn_;
  uint64_t initial_RTO_ms_;

  // ---- 本实现新增的状态 ----
  // 已发送但尚未被确认的一段（保留绝对序号，便于判断是否被累积确认覆盖）
  struct Segment
  {
    uint64_t start {};       // 起始绝对 seqno
    TCPSenderMessage msg {}; // 发出去的原样报文，重传时直接重发它
  };

  uint64_t next_seqno_ {}; // 下一个要分配的绝对 seqno（0 表示 SYN 还没发出）
  uint64_t ack_seqno_ {};  // 最早一个还没被确认的绝对 seqno
  uint64_t rto_ms_ {};     // 当前 RTO，超时后翻倍，确认到新数据后复原
  uint64_t timer_ms_ {};   // 距离上次重置计时器已经过去的时间
  bool timer_running_ {};  // 有在途数据时才计时
  uint64_t consecutive_retransmissions_ {};
  uint16_t window_size_ { 1 }; // 对端最近通告的窗口；初始给 1，保证 SYN 能发出去
  bool fin_sent_ {};
  std::deque<Segment> outstanding_ {}; // 头部是最早的未确认段
};
