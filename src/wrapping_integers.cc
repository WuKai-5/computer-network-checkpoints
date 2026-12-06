#include "wrapping_integers.hh"

using namespace std;

Wrap32 Wrap32::wrap( uint64_t n, Wrap32 zero_point )
{
  // 绝对序号 n 相对零点 zero_point 偏移多少，再截断到 32 位。
  // 无符号溢出本身就是模 2^32 运算，所以直接相加即可。
  return Wrap32 { zero_point.raw_value_ + static_cast<uint32_t>( n ) };
}

uint64_t Wrap32::unwrap( Wrap32 zero_point, uint64_t checkpoint ) const
{
  constexpr uint64_t MOD = 1ULL << 32;   // 2^32
  constexpr uint64_t HALF = 1ULL << 31;  // 半个 2^32

  // 相对零点的偏移量（在 2^32 空间里），取值范围 [0, 2^32)
  const uint64_t base = static_cast<uint64_t>( raw_value_ - zero_point.raw_value_ );

  // 所有能 wrap 成这个值的绝对序号是 base + k*2^32。
  // 先取和 checkpoint 处在同一个「周期」的那一个。
  uint64_t candidate = base + ( checkpoint / MOD ) * MOD;

  // 离 checkpoint 最近的一档只可能是 candidate 或它前后各差一个 2^32 的邻居。
  if ( candidate <= checkpoint ) {
    if ( checkpoint - candidate > HALF ) {
      candidate += MOD; // 往上取一档更近
    }
  } else if ( candidate - checkpoint > HALF ) {
    if ( candidate >= MOD ) {
      candidate -= MOD; // 往下取一档更近
    }
    // 否则最近的那个会是负数（绝对序号不允许为负），保留 candidate。
  }

  return candidate;
}
