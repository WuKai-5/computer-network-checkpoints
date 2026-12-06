#include "byte_stream.hh"

#include <algorithm>
#include <stdexcept>

using namespace std;

ByteStream::ByteStream( uint64_t capacity ) : capacity_( capacity ) {}

// Push data to stream, but only as much as available capacity allows.
void Writer::push( string data )
{
  if ( is_closed_ ) {
    // 关闭之后不再接收任何新数据；已缓冲的数据仍然可以正常读走。
    return;
  }

  // 只接收「剩余容量」允许的部分，超出的直接丢弃（不报错、不阻塞）。
  const size_t to_push = min( data.size(), static_cast<size_t>( available_capacity() ) );
  if ( to_push == 0 ) {
    return;
  }

  // 整块追加，避免逐字节拼接带来的性能损失（speed test 要求 >= 0.1 Gbit/s）。
  buffer_.append( data.data(), to_push );
  bytes_pushed_ += to_push;
}

// Signal that the stream has reached its ending. Nothing more will be written.
void Writer::close()
{
  is_closed_ = true;
}

// Has the stream been closed?
bool Writer::is_closed() const
{
  return is_closed_;
}

// How many bytes can be pushed to the stream right now?
uint64_t Writer::available_capacity() const
{
  // 占用量 = 累计写入 - 累计弹出（即 bytes_buffered 的等价表达）。
  return capacity_ - ( bytes_pushed_ - bytes_popped_ );
}

// Total number of bytes cumulatively pushed to the stream
uint64_t Writer::bytes_pushed() const
{
  return bytes_pushed_;
}

// Peek at the next bytes in the buffer -- ideally as many as possible.
// It's not required to return a string_view of the *whole* buffer, but
// if the peeked string_view is only one byte at a time, it will probably force
// the caller to do a lot of extra work.
string_view Reader::peek() const
{
  if ( read_offset_ >= buffer_.size() ) {
    // 空视图：此时 buffer_ 可能为空（data() 可能为 nullptr），不能直接做指针运算。
    return {};
  }
  return string_view( buffer_.data() + read_offset_, buffer_.size() - read_offset_ );
}

// Remove `len` bytes from the buffer.
void Reader::pop( uint64_t len )
{
  if ( len > bytes_buffered() ) {
    throw runtime_error( "ByteStream::pop(): len exceeds bytes_buffered()" );
  }

  read_offset_ += len;
  bytes_popped_ += len;

  // 空间回收：已读前缀超过总量一半时整体前移一次。
  // 这样「搬移」的摊还代价是 O(1)，同时不会让 buffer_ 随流长度无限增长。
  if ( read_offset_ > buffer_.size() / 2 ) {
    buffer_.erase( 0, read_offset_ );
    read_offset_ = 0;
  }
}

// Is the stream finished (closed and fully popped)?
bool Reader::is_finished() const
{
  // 两个条件缺一不可：已关闭，且缓冲区已空。
  return is_closed_ and bytes_buffered() == 0;
}

// Number of bytes currently buffered (pushed and not popped)
uint64_t Reader::bytes_buffered() const
{
  return bytes_pushed_ - bytes_popped_;
}

// Total number of bytes cumulatively popped from stream
uint64_t Reader::bytes_popped() const
{
  return bytes_popped_;
}
