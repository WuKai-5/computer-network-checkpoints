#include "router.hh"
#include "debug.hh"

#include <iostream>
#include <utility>

using namespace std;

// route_prefix: The "up-to-32-bit" IPv4 address prefix to match the datagram's destination address against
// prefix_length: For this route to be applicable, how many high-order (most-significant) bits of
//    the route_prefix will need to match the corresponding bits of the datagram's destination address?
// next_hop: The IP address of the next hop. Will be empty if the network is directly attached to the router (in
//    which case, the next hop address should be the datagram's final destination).
// interface_num: The index of the interface to send the datagram out on.
void Router::add_route( const uint32_t route_prefix,
                        const uint8_t prefix_length,
                        const optional<Address> next_hop,
                        const size_t interface_num )
{
  cerr << "DEBUG: adding route " << Address::from_ipv4_numeric( route_prefix ).ip() << "/"
       << static_cast<int>( prefix_length ) << " => " << ( next_hop.has_value() ? next_hop->ip() : "(direct)" )
       << " on interface " << interface_num << "\n";

  routes_.push_back( RouteEntry { route_prefix, prefix_length, next_hop, interface_num } );
}

// 比较 addr 与 route_prefix 的最高 prefix_length 位是否相同。
bool Router::prefix_match( const uint32_t addr, const uint32_t route_prefix, const uint8_t prefix_length )
{
  // /0 是默认路由，任何地址都"匹配"（注意此时不能做 32 位左移，那是未定义行为）
  if ( prefix_length == 0 ) {
    return true;
  }

  // 把高 prefix_length 位之外的部分全部置 0，剩下的一次按位与就能比出前缀
  // prefix_length 取值 1..32，(32 - prefix_length) 取值 0..31，左移是安全的
  const uint32_t mask = ~uint32_t { 0 } << ( 32 - prefix_length );
  return ( addr & mask ) == ( route_prefix & mask );
}

// Go through all the interfaces, and route every incoming datagram to its proper outgoing interface.
void Router::route()
{
  // 路由器不关心链路层细节：从每个接口掏出已解出的 IPv4 数据报，逐个转发
  for ( const auto& iface : interfaces_ ) {
    auto& queue = iface->datagrams_received();
    while ( not queue.empty() ) {
      InternetDatagram dgram = std::move( queue.front() );
      queue.pop();

      // 最长前缀匹配：在所有命中的路由里，挑前缀最长的那个
      const RouteEntry* best = nullptr;
      for ( const auto& route : routes_ ) {
        if ( not prefix_match( dgram.header.dst, route.route_prefix, route.prefix_length ) ) {
          continue;
        }
        if ( best == nullptr or route.prefix_length > best->prefix_length ) {
          best = &route;
        }
      }

      // 一条都不命中：无路可走，丢弃
      if ( best == nullptr ) {
        continue;
      }

      // TTL：本来就是 0，或减 1 之后变成 0，都要丢弃（<=1 正好覆盖这两种情况，
      // 也避免了 uint8_t 从 0 减 1 回绕成 255）
      if ( dgram.header.ttl <= 1 ) {
        continue;
      }
      dgram.header.ttl--;
      dgram.header.compute_checksum(); // TTL 变了，IPv4 头校验和必须重算

      // 直连网络没有 next_hop，下一跳就是数据报自己的目的地址
      const Address next_hop
        = best->next_hop.has_value() ? *best->next_hop : Address::from_ipv4_numeric( dgram.header.dst );

      interface( best->interface_num )->send_datagram( std::move( dgram ), next_hop );
    }
  }
}
