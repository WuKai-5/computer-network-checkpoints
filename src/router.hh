#pragma once

#include "exception.hh"
#include "network_interface.hh"

#include <cstdint>
#include <optional>
#include <vector>

// \brief A router that has multiple network interfaces and
// performs longest-prefix-match routing between them.
class Router
{
public:
  // Add an interface to the router
  // \param[in] interface an already-constructed network interface
  // \returns The index of the interface after it has been added to the router
  size_t add_interface( std::shared_ptr<NetworkInterface> interface )
  {
    interfaces_.push_back( notnull( "add_interface", std::move( interface ) ) );
    return interfaces_.size() - 1;
  }

  // Access an interface by index
  std::shared_ptr<NetworkInterface> interface( const size_t N ) { return interfaces_.at( N ); }

  // Add a route (a forwarding rule)
  void add_route( uint32_t route_prefix,
                  uint8_t prefix_length,
                  std::optional<Address> next_hop,
                  size_t interface_num );

  // Route packets between the interfaces
  void route();

private:
  // ===== check6：路由表项 =====
  // 一条路由就是一条"匹配-动作"规则：目的地址命中 prefix/prefix_length
  // 描述的网络时，交给 interface_num 号接口，发往 next_hop
  // （next_hop 为空表示该网络与路由器直连，下一跳就是数据报自己的目的地址）。
  struct RouteEntry
  {
    uint32_t route_prefix {};
    uint8_t prefix_length {};
    std::optional<Address> next_hop {};
    size_t interface_num {};
  };

  // 路由表。按"前缀长度最大者优先"线性查找即可（表项很少，O(N) 完全够用）
  std::vector<RouteEntry> routes_ {};

  // 判断 addr 的高 prefix_length 位是否与 route_prefix 的高 prefix_length 位相同
  static bool prefix_match( uint32_t addr, uint32_t route_prefix, uint8_t prefix_length );

  // The router's collection of network interfaces
  std::vector<std::shared_ptr<NetworkInterface>> interfaces_ {};
};
