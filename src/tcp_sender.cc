#include "tcp_sender.hh"

#include "tcp_config.hh"

#include <algorithm>
#include <cstdint>
#include <string>
#include <string_view>

using namespace std;

// How many sequence numbers are outstanding?
uint64_t TCPSender::sequence_numbers_in_flight() const
{
  return next_seqno_ - ack_seqno_;
}

// How many consecutive retransmissions have happened?
uint64_t TCPSender::consecutive_retransmissions() const
{
  return consecutive_retransmissions_;
}

void TCPSender::push( const TransmitFunction& transmit )
{
  while ( true ) {
    // 在途序号数，以及窗口还剩多少格
    const uint64_t outstanding = next_seqno_ - ack_seqno_;
    uint64_t available = window_size_ > outstanding ? window_size_ - outstanding : 0;

    // 窗口为零且没有在途数据时发 1 字节探测段：对端的窗口更新可能丢了，
    // 什么都不发就永远等不到 ACK，会死锁。
    const bool probing = ( window_size_ == 0 and outstanding == 0 );
    if ( probing ) {
      available = 1;
    }
    if ( available == 0 ) {
      break;
    }

    // SYN 是流的第一个序号，占掉一格
    const bool syn = ( next_seqno_ == 0 );
    const uint64_t room = available - ( syn ? 1 : 0 );

    // 负载长度同时受窗口剩余、单段上限、缓冲区里真正的字节数限制
    const string_view peek = reader().peek();
    const size_t payload_len = min<size_t>(
      min<size_t>( peek.size(), TCPConfig::MAX_PAYLOAD_SIZE ), static_cast<size_t>( room ) );

    // FIN 也占一格，且必须等数据全部发出去之后才能带
    bool fin = false;
    if ( not fin_sent_ and writer().is_closed() and payload_len == peek.size()
         and room >= payload_len + 1 ) {
      fin = true;
    }

    if ( not syn and payload_len == 0 and not fin ) {
      break; // 实在没东西可发
    }

    TCPSenderMessage message { Wrap32::wrap( next_seqno_, isn_ ) };
    message.SYN = syn;
    message.payload = string( peek.substr( 0, payload_len ) );
    message.FIN = fin;
    // 流出错后发出去的每一段都要带 RST，告诉对端别再等了
    message.RST = writer().has_error();

    if ( payload_len > 0 ) {
      reader().pop( payload_len );
    }

    const uint64_t start = next_seqno_;
    next_seqno_ += ( syn ? 1 : 0 ) + payload_len + ( fin ? 1 : 0 );
    if ( fin ) {
      fin_sent_ = true;
    }

    // 留底，超时时要原样重发这一段
    outstanding_.push_back( Segment { start, message } );
    transmit( message );

    // 计时器只在有在途数据时运行；已经在跑就不重置（发新段不重启计时器）
    if ( not timer_running_ ) {
      timer_running_ = true;
      timer_ms_ = 0;
    }
  }
}

TCPSenderMessage TCPSender::make_empty_message() const
{
  TCPSenderMessage message { Wrap32::wrap( next_seqno_, isn_ ) };
  message.RST = writer().has_error();
  return message;
}

void TCPSender::receive( const TCPReceiverMessage& msg )
{
  // 对端报告流出错，本端也标记错误
  if ( msg.RST ) {
    writer().set_error();
    return;
  }

  window_size_ = msg.window_size;
  if ( not msg.ackno.has_value() ) {
    return;
  }

  const uint64_t ack = msg.ackno->unwrap( isn_, next_seqno_ );

  // 确认到还没发出去的位置（不可能），或重复 / 过期 ACK：只更新窗口
  if ( ack > next_seqno_ or ack <= ack_seqno_ ) {
    return;
  }

  ack_seqno_ = ack;

  // 确认到新数据：连续重传计数归零，RTO 复原，计时器重新开始
  consecutive_retransmissions_ = 0;
  rto_ms_ = initial_RTO_ms_;

  // 丢掉已被累积确认完全覆盖的段
  while ( not outstanding_.empty()
          and outstanding_.front().start + outstanding_.front().msg.sequence_length() <= ack_seqno_ ) {
    outstanding_.pop_front();
  }

  if ( next_seqno_ == ack_seqno_ ) {
    timer_running_ = false;
    timer_ms_ = 0;
  } else {
    timer_ms_ = 0;
  }
}

void TCPSender::tick( uint64_t ms_since_last_tick, const TransmitFunction& transmit )
{
  if ( not timer_running_ ) {
    return;
  }

  timer_ms_ += ms_since_last_tick;
  if ( timer_ms_ < rto_ms_ ) {
    return;
  }

  // 超时：重传最早一个未确认的段，然后退避
  timer_ms_ = 0;
  if ( outstanding_.empty() ) {
    timer_running_ = false;
    return;
  }

  transmit( outstanding_.front().msg );
  consecutive_retransmissions_++;

  // 窗口为零时不加倍（探测段不是拥塞信号）；否则指数退避
  if ( window_size_ > 0 and rto_ms_ <= UINT64_MAX / 2 ) {
    rto_ms_ *= 2;
  }
}
