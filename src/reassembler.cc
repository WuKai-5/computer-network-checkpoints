#include "reassembler.hh"

#include <algorithm>
#include <cstdint>
#include <iterator>
#include <utility>

using namespace std;

void Reassembler::insert( uint64_t first_index, string data, bool is_last_substring )
{
  // 先记住流的结束位置：即使这段数据本身被容量裁掉，结束位置也要记下来，
  // 否则输出流永远不会关闭。
  if ( is_last_substring ) {
    has_eof_ = true;
    eof_index_ = ( data.size() > UINT64_MAX - first_index ) ? UINT64_MAX : first_index + data.size();
  }

  // 可接收窗口的右边界 = 已交付位置 + 当前可用容量。
  // 因为「已写入 output_ 但尚未被应用读走」的字节也占着容量，
  // available_capacity() 已经把它们在容量里扣掉了，所以这里不用再加 bytes_buffered()。
  const uint64_t first_unacceptable = first_unassembled_ + output_.writer().available_capacity();

  if ( data.empty() or first_index >= first_unacceptable ) {
    // 空段，或整段都落在窗口之外（这部分数据即使空洞补齐也放不下）→ 丢弃。
    try_close();
    return;
  }

  const uint64_t end_index = ( data.size() > UINT64_MAX - first_index ) ? UINT64_MAX : first_index + data.size();

  // 已交付的前缀不必再存；容量之外的尾部直接丢弃。
  const uint64_t begin = max( first_index, first_unassembled_ );
  const uint64_t end = min( end_index, first_unacceptable );
  if ( begin >= end ) {
    try_close();
    return;
  }

  // 找出 [begin, end) 中尚未收到的部分，按「起始索引」拆成若干段存入 buffer_。
  uint64_t cursor = begin;
  auto it = buffer_.lower_bound( cursor );

  // 先看前一个段是否已经覆盖 cursor（重叠情形）
  if ( it != buffer_.begin() ) {
    const auto prev = std::prev( it );
    const uint64_t prev_end = prev->first + prev->second.size();
    if ( cursor < prev_end ) {
      cursor = min( prev_end, end );
    }
  }

  while ( cursor < end and it != buffer_.end() and it->first < end ) {
    const uint64_t seg_begin = it->first;
    const uint64_t seg_end = it->first + it->second.size();
    if ( cursor < seg_begin ) {
      // [cursor, seg_begin) 是新数据
      store( cursor, min( seg_begin, end ), data, first_index );
    }
    if ( seg_end > cursor ) {
      cursor = seg_end;
    }
    if ( cursor >= end ) {
      break;
    }
    ++it;
  }

  if ( cursor < end ) {
    store( cursor, end, data, first_index );
  }

  // 空洞补齐后，把连续的数据尽可能往前推。
  deliver();
  try_close();
}

void Reassembler::store( uint64_t begin, uint64_t end, const string& data, uint64_t base )
{
  const size_t offset = static_cast<size_t>( begin - base );
  const size_t length = static_cast<size_t>( end - begin );
  buffer_[begin] = data.substr( offset, length );
  bytes_pending_ += length;
}

void Reassembler::deliver()
{
  while ( not buffer_.empty() ) {
    auto it = buffer_.begin();
    if ( it->first != first_unassembled_ ) {
      // 起始索引不等于「下一个应交付位置」→ 前面还有空洞，只能等。
      break;
    }

    bytes_pending_ -= it->second.size();
    first_unassembled_ += it->second.size();
    output_.writer().push( std::move( it->second ) ); // 移动语义，避免整段拷贝
    buffer_.erase( it );
  }
}

void Reassembler::try_close()
{
  // 知道结束位置，且已经交付到（或越过）结束位置，才能关闭输出流。
  if ( has_eof_ and first_unassembled_ >= eof_index_ ) {
    output_.writer().close();
  }
}

// How many bytes are stored in the Reassembler itself?
// This function is for testing only; don't add extra state to support it.
uint64_t Reassembler::count_bytes_pending() const
{
  return bytes_pending_;
}
