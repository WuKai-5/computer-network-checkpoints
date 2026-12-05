#include <iostream>

#include "arp_message.hh"
#include "debug.hh"
#include "ethernet_frame.hh"
#include "exception.hh"
#include "helpers.hh"
#include "network_interface.hh"

using namespace std;

//! \param[in] ethernet_address Ethernet (what ARP calls "hardware") address of the interface
//! \param[in] ip_address IP (what ARP calls "protocol") address of the interface
NetworkInterface::NetworkInterface( string_view name,
                                    shared_ptr<OutputPort> port,
                                    const EthernetAddress& ethernet_address,
                                    const Address& ip_address )
  : name_( name )
  , port_( notnull( "OutputPort", move( port ) ) )
  , ethernet_address_( ethernet_address )
  , ip_address_( ip_address )
{
  cerr << "DEBUG: Network interface has Ethernet address " << to_string( ethernet_address_ ) << " and IP address "
       << ip_address.ip() << "\n";
}

void NetworkInterface::send_ipv4_frame( const InternetDatagram& dgram, const EthernetAddress& dst )
{
  EthernetFrame frame;
  frame.header.src = ethernet_address_;
  frame.header.dst = dst;
  frame.header.type = EthernetHeader::TYPE_IPv4;
  frame.payload = serialize( dgram );
  transmit( frame );
}

void NetworkInterface::send_arp_request( uint32_t target_ip )
{
  ARPMessage request;
  request.opcode = ARPMessage::OPCODE_REQUEST;
  request.sender_ethernet_address = ethernet_address_;
  request.sender_ip_address = ip_address_.ipv4_numeric();
  request.target_ethernet_address = {}; // 请求时还不知道，填 0
  request.target_ip_address = target_ip;

  EthernetFrame frame;
  frame.header.src = ethernet_address_;
  frame.header.dst = ETHERNET_BROADCAST;
  frame.header.type = EthernetHeader::TYPE_ARP;
  frame.payload = serialize( request );
  transmit( frame );
}

void NetworkInterface::learn_mapping( uint32_t ip, const EthernetAddress& eth )
{
  // 学到/刷新一条映射（来自 ARP 请求或 ARP 回复都算）
  arp_table_[ip] = { .ethernet_address = eth, .expires_at_ms = time_ms_ + ARP_TTL_MS };
}

void NetworkInterface::flush_pending( uint32_t ip )
{
  // 该 IP 之前一直在等 ARP，现在映射已经有了，把排队的数据报全部发出去
  auto it = pending_arp_.find( ip );
  if ( it == pending_arp_.end() ) {
    return;
  }
  const auto arp_it = arp_table_.find( ip );
  if ( arp_it == arp_table_.end() ) {
    return;
  }
  const EthernetAddress dst = arp_it->second.ethernet_address;
  for ( const auto& dgram : it->second.waiting ) {
    send_ipv4_frame( dgram, dst );
  }
  pending_arp_.erase( it );
}

//! \param[in] dgram the IPv4 datagram to be sent
//! \param[in] next_hop the IP address of the interface to send it to (typically a router or default gateway, but
//! may also be another host if directly connected to the same network as the destination) Note: the Address type
//! can be converted to a uint32_t (raw 32-bit IP address) by using the Address::ipv4_numeric() method.
void NetworkInterface::send_datagram( InternetDatagram dgram, const Address& next_hop )
{
  const uint32_t dst_ip = next_hop.ipv4_numeric();

  // 1) 已经知道下一跳的 Ethernet 地址：直接封装发出
  const auto it = arp_table_.find( dst_ip );
  if ( it != arp_table_.end() and time_ms_ < it->second.expires_at_ms ) {
    send_ipv4_frame( dgram, it->second.ethernet_address );
    return;
  }

  // 2) 不知道：先把数据报排队，必要时广播一个 ARP 请求（同一 IP 5 秒内只问一次）
  auto& pending = pending_arp_[dst_ip];
  if ( pending.waiting.empty() ) {
    pending.request_time_ms = time_ms_;
    send_arp_request( dst_ip );
    debug( "ARP 请求 {}（本地时间 {} ms）", dst_ip, time_ms_ );
  }
  pending.waiting.push_back( move( dgram ) );
}

//! \param[in] frame the incoming Ethernet frame
void NetworkInterface::recv_frame( EthernetFrame frame )
{
  // 不是发给本机的帧一律丢弃（ARP 广播除外）
  if ( frame.header.dst != ethernet_address_ and frame.header.dst != ETHERNET_BROADCAST ) {
    return;
  }

  if ( frame.header.type == EthernetHeader::TYPE_IPv4 ) {
    // 只有直接发给本机 Ethernet 地址的 IPv4 帧才上交
    if ( frame.header.dst != ethernet_address_ ) {
      return;
    }
    InternetDatagram dgram;
    if ( not parse( dgram, frame.payload ) ) {
      debug( "收到的 IPv4 帧解析失败，丢弃" );
      return;
    }
    datagrams_received_.push( move( dgram ) );
    return;
  }

  if ( frame.header.type != EthernetHeader::TYPE_ARP ) {
    return; // 其它类型的链路层帧不支持
  }

  ARPMessage arp;
  if ( not parse( arp, frame.payload ) or not arp.supported() ) {
    debug( "收到无法解析/不支持的 ARP 帧，丢弃" );
    return;
  }

  // ARP 的 sender 字段就是一条可用的映射（请求和回复都一样）
  learn_mapping( arp.sender_ip_address, arp.sender_ethernet_address );

  // 问的是本机 IP：回一个 ARP reply（先回包，再释放排队的数据报）
  if ( arp.opcode == ARPMessage::OPCODE_REQUEST and arp.target_ip_address == ip_address_.ipv4_numeric() ) {
    ARPMessage reply;
    reply.opcode = ARPMessage::OPCODE_REPLY;
    reply.sender_ethernet_address = ethernet_address_;
    reply.sender_ip_address = ip_address_.ipv4_numeric();
    reply.target_ethernet_address = arp.sender_ethernet_address;
    reply.target_ip_address = arp.sender_ip_address;

    EthernetFrame reply_frame;
    reply_frame.header.src = ethernet_address_;
    reply_frame.header.dst = arp.sender_ethernet_address;
    reply_frame.header.type = EthernetHeader::TYPE_ARP;
    reply_frame.payload = serialize( reply );
    transmit( reply_frame );
  }

  // 有了这条映射，可能可以放出之前排队的数据报
  flush_pending( arp.sender_ip_address );
}

//! \param[in] ms_since_last_tick the number of milliseconds since the last call to this method
void NetworkInterface::tick( const size_t ms_since_last_tick )
{
  time_ms_ += ms_since_last_tick;

  // 过期的映射要忘掉
  for ( auto it = arp_table_.begin(); it != arp_table_.end(); ) {
    if ( time_ms_ >= it->second.expires_at_ms ) {
      it = arp_table_.erase( it );
    } else {
      ++it;
    }
  }

  // 超过 5 秒还没等到 ARP 回复：放弃这次解析，排队的数据报一并丢弃
  for ( auto it = pending_arp_.begin(); it != pending_arp_.end(); ) {
    if ( time_ms_ >= it->second.request_time_ms + ARP_RETRY_MS ) {
      debug( "ARP 解析超时，丢弃 {} 个排队数据报", it->second.waiting.size() );
      it = pending_arp_.erase( it );
    } else {
      ++it;
    }
  }
}
