#pragma once

#include "address.hh"
#include "ethernet_frame.hh"
#include "ipv4_datagram.hh"

#include <cstdint>
#include <deque>
#include <memory>
#include <queue>
#include <string_view>
#include <unordered_map>

// A "network interface" that connects IP (the internet layer, or network layer)
// with Ethernet (the network access layer, or link layer).

// This module is the lowest layer of a TCP/IP stack
// (connecting IP with the lower-layer network protocol,
// e.g. Ethernet). But the same module is also used repeatedly
// as part of a router: a router generally has many network
// interfaces, and the router's job is to route Internet datagrams
// between the different interfaces.

// The network interface translates datagrams (coming from the
// "customer," e.g. a TCP/IP stack or router) into Ethernet
// frames. To fill in the Ethernet destination address, it looks up
// the Ethernet address of the next IP hop of each datagram, making
// requests with the [Address Resolution Protocol](\ref rfc::rfc826).
// In the opposite direction, the network interface accepts Ethernet
// frames, checks if they are intended for it, and if so, processes
// the the payload depending on its type. If it's an IPv4 datagram,
// the network interface passes it up the stack. If it's an ARP
// request or reply, the network interface processes the frame
// and learns or replies as necessary.
class NetworkInterface
{
public:
  // An abstraction for the physical output port where the NetworkInterface sends Ethernet frames
  class OutputPort
  {
  public:
    virtual void transmit( const NetworkInterface& sender, const EthernetFrame& frame ) = 0;
    virtual ~OutputPort() = default;
  };

  // Construct a network interface with given Ethernet (network-access-layer) and IP (internet-layer)
  // addresses
  NetworkInterface( std::string_view name,
                    std::shared_ptr<OutputPort> port,
                    const EthernetAddress& ethernet_address,
                    const Address& ip_address );

  // Sends an Internet datagram, encapsulated in an Ethernet frame (if it knows the Ethernet destination
  // address). Will need to use [ARP](\ref rfc::rfc826) to look up the Ethernet destination address for the next
  // hop. Sending is accomplished by calling `transmit()` (a member variable) on the frame.
  void send_datagram( InternetDatagram dgram, const Address& next_hop );

  // Receives an Ethernet frame and responds appropriately.
  // If type is IPv4, pushes the datagram to the datagrams_in queue.
  // If type is ARP request, learn a mapping from the "sender" fields, and send an ARP reply.
  // If type is ARP reply, learn a mapping from the "sender" fields.
  void recv_frame( EthernetFrame frame );

  // Called periodically when time elapses
  void tick( size_t ms_since_last_tick );

  // Accessors
  const std::string& name() const { return name_; }
  const OutputPort& output() const { return *port_; }
  OutputPort& output() { return *port_; }
  std::queue<InternetDatagram>& datagrams_received() { return datagrams_received_; }

private:
  // Human-readable name of the interface
  std::string name_;

  // The physical output port (+ a helper function `transmit` that uses it to send an Ethernet frame)
  std::shared_ptr<OutputPort> port_;
  void transmit( const EthernetFrame& frame ) const { port_->transmit( *this, frame ); }

  // Ethernet (known as hardware, network-access-layer, or link-layer) address of the interface
  EthernetAddress ethernet_address_;

  // IP (known as internet-layer or network-layer) address of the interface
  Address ip_address_;

  // Datagrams that have been received
  std::queue<InternetDatagram> datagrams_received_ {};

  // ===== check5：ARP 与链路层状态 =====

  // ARP 表项：IP -> Ethernet，以及它在何时过期
  struct ARPEntry
  {
    EthernetAddress ethernet_address {};
    uint64_t expires_at_ms {};
  };

  // 正在等待 ARP 回复的数据报队列（每个目的 IP 一个）
  struct PendingARP
  {
    uint64_t request_time_ms {};
    std::deque<InternetDatagram> waiting {};
  };

  std::unordered_map<uint32_t, ARPEntry> arp_table_ {};     // IPv4 地址 -> Ethernet 地址
  std::unordered_map<uint32_t, PendingARP> pending_arp_ {}; // 等待中的 ARP 解析
  uint64_t time_ms_ {};                                     // 单调递增的毫秒时钟（tick 累加）

  static constexpr uint64_t ARP_TTL_MS = 30'000;   // 映射存活 30 秒
  static constexpr uint64_t ARP_RETRY_MS = 5'000;  // 同一 IP 的 ARP 请求最多 5 秒一次

  // 广播一个 ARP 请求，询问 target_ip 的 Ethernet 地址
  void send_arp_request( uint32_t target_ip );

  // 把 IPv4 数据报封装成以太网帧发出
  void send_ipv4_frame( const InternetDatagram& dgram, const EthernetAddress& dst );

  // 学到一条 IP->Ethernet 映射（只记录，不发送任何帧）
  void learn_mapping( uint32_t ip, const EthernetAddress& eth );

  // 若该 IP 有排队等待的数据报，用已知的映射把它们全部发出
  void flush_pending( uint32_t ip );
};
