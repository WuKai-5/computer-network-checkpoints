#include "debug.hh"
#include "socket.hh"

#include <cstdlib>
#include <iostream>
#include <span>
#include <string>

using namespace std;

namespace {
void get_URL( const string& host, const string& path )
{
  // 1. 建 TCP 套接字，连到 host 的 http 服务（"http" 由 /etc/services 解析成 80 端口）
  TCPSocket sock;
  sock.connect( Address( host, "http" ) );

  // 2. 拼请求：每行以 CRLF 结尾，最后再补一个空行（两个 CRLF）
  const string request = "GET " + path + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Connection: close\r\n"
                         + "\r\n";

  // 3. 一次把整个请求写完（write_all 内部保证写满）
  sock.write_all( request );

  // 4. 循环读，直到对端关闭连接（read 返回 0 时 eof 置位）
  while ( not sock.eof() ) {
    string buffer {};
    sock.read( buffer );
    cout << buffer;
  }
}

} // namespace

int main( int argc, char* argv[] )
{
  try {
    if ( argc <= 0 ) {
      abort(); // For sticklers: don't try to access argv[0] if argc <= 0.
    }

    auto args = span( argv, argc );

    // The program takes two command-line arguments: the hostname and "path" part of the URL.
    // Print the usage message unless there are these two arguments (plus the program name
    // itself, so arg count = 3 in total).
    if ( argc != 3 ) {
      cerr << "Usage: " << args.front() << " HOST PATH\n";
      cerr << "\tExample: " << args.front() << " stanford.edu /class/cs144\n";
      return EXIT_FAILURE;
    }

    // Get the command-line arguments.
    const string host { args[1] };
    const string path { args[2] };

    // Call the student-written function.
    get_URL( host, path );
  } catch ( const exception& e ) {
    cerr << e.what() << "\n";
    return EXIT_FAILURE;
  }

  return EXIT_SUCCESS;
}
