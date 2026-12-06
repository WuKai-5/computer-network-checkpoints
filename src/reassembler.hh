#pragma once

#include "byte_stream.hh"

#include <map>

class Reassembler
{
public:
  // Construct Reassembler to write into given ByteStream.
  explicit Reassembler( ByteStream&& output ) : output_( std::move( output ) ) {}

  /*
   * Insert a new substring to be reassembled into a ByteStream.
   *   `first_index`: the index of the first byte of the substring
   *   `data`: the substring itself
   *   `is_last_substring`: this substring represents the end of the stream
   *   `output`: a mutable reference to the Writer
   *
   * The Reassembler's job is to reassemble the indexed substrings (possibly out-of-order
   * and possibly overlapping) back into the original ByteStream. As soon as the Reassembler
   * learns the next byte in the stream, it should write it to the output.
   *
   * If the Reassembler learns about bytes that fit within the stream's available capacity
   * but can't yet be written (because earlier bytes remain unknown), it should store them
   * internally until the gaps are filled in.
   *
   * The Reassembler should discard any bytes that lie beyond the stream's available capacity
   * (i.e., bytes that couldn't be written even if earlier gaps get filled in).
   *
   * The Reassembler should close the stream after writing the last byte.
   */
  void insert( uint64_t first_index, std::string data, bool is_last_substring );

  // How many bytes are stored in the Reassembler itself?
  // This function is for testing only; don't add extra state to support it.
  uint64_t count_bytes_pending() const;

  // Access output stream reader
  Reader& reader() { return output_.reader(); }
  const Reader& reader() const { return output_.reader(); }

  // Access output stream writer, but const-only (can't write from outside)
  const Writer& writer() const { return output_.writer(); }

private:
  ByteStream output_;

  // ---- 本实现新增的状态 ----
  // 说明：只保存「不能立刻交付」的数据；所有可交付的数据都会同步写进 output_。
  std::map<uint64_t, std::string> buffer_ {}; // 起始索引 -> 尚未交付的数据段（按索引有序、互不重叠）
  uint64_t first_unassembled_ {};             // 下一个应交付给 output_ 的索引（即已交付字节数）
  uint64_t bytes_pending_ {};                 // 上面 buffer_ 里所有数据段的字节总数
  bool has_eof_ {};                           // 是否已知道流的结束位置
  uint64_t eof_index_ {};                     // 结束位置（最后一个字节的索引 + 1）

  void store( uint64_t begin, uint64_t end, const std::string& data, uint64_t base );
  void deliver();
  void try_close();
};
