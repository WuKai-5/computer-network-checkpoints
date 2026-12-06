Checkpoint 6 Writeup
====================

My name: 伍凯锴

My SUNet ID: [redacted]

I collaborated with: none

I would like to thank/reward these classmates for their help: none

This checkpoint took me about 3 hours to do. I did attend the lab session.

Program Structure and Design of the Router
------------------------------------------

### Data structure

The routing table is a plain `std::vector<RouteEntry>`:

    struct RouteEntry
    {
      uint32_t route_prefix;
      uint8_t prefix_length;
      std::optional<Address> next_hop;
      size_t interface_num;
    };

`add_route()` therefore does nothing but append one entry, and the
`optional<Address>` keeps the "directly attached vs. next router"
distinction inside the entry itself, so no extra flag is needed.

### Longest-prefix match

`route()` walks every interface, drains each one's
`datagrams_received()` queue, and for each datagram does a linear scan
of the table:

1. keep the best entry seen so far, and replace it whenever a matching
   entry has a strictly larger `prefix_length`;
2. if nothing matched, drop the datagram;
3. otherwise decrement TTL, recompute the IPv4 header checksum, and
   call `interface(interface_num)->send_datagram()`.

### Why O(N) linear scan

The test network has 9 routes; a real backbone router would have
millions. A trie keyed on 32-bit prefixes would give O(32) lookup, but
for N in the tens a linear scan is both faster in wall-clock terms
(cache-friendly, no allocation) and far less error-prone. The PDF also
explicitly allows O(N) per datagram, so I deliberately chose the
simple version and documented it instead of optimising early.

### Prefix comparison

The interesting bit is comparing the top N bits for 0 <= N <= 32.
Shifting a 32-bit value left by 32 is undefined behaviour, so /0 is
special-cased first:

    if (prefix_length == 0) return true;          // default route
    const uint32_t mask = ~uint32_t{0} << (32 - prefix_length);
    return (addr & mask) == (route_prefix & mask);

Masking *both* sides matters: the test adds the route
`128.30.76.255/16`, whose low 16 bits are not zero, so comparing raw
prefixes instead of masked ones would wrongly reject it.

Implementation Challenges:
--------------------------

1. TTL bookkeeping with `uint8_t`. Decrementing 0 wraps around to 255,
so "decrement then test for zero" silently forwards expired datagrams.
I test `ttl <= 1` *before* decrementing, which covers both "was zero"
and "becomes zero".

2. Checksum. The test harness compares datagrams by *serialising* them
(`equal()` uses `serialize()`), so the header checksum is part of the
comparison. Decrementing TTL without `compute_checksum()` makes every
forwarded datagram differ from the expected one.

3. Undefined-behaviour shift. `32 - prefix_length` is exactly 32 for a
default route; UBSan caught nothing only because I special-cased /0
before running the tests.

Debugging was mostly reading the harness output: it prints every frame
that crosses each simulated segment plus the full IPv4 header, which
made "wrong interface" and "ttl off by one" trivially visible.

Remaining Bugs:
-------------

None known; all four test binaries in the check6 target pass. Two
deliberate simplifications worth noting: the router does not emit ICMP
"time exceeded"/"destination unreachable" messages (the PDF says this
is not required), and there is no route cache, so every datagram pays
the full O(N) scan.

- If applicable: I received help from a former student in this class,
  another expert, or a chatbot or other AI system (e.g. ChatGPT,
  Gemini, Claude, etc.), with the following questions or prompts:
  [used an AI assistant to review the longest-prefix masking logic and
  the TTL/checksum ordering]

- Optional: I had unexpected difficulty with: the masked-prefix
  subtlety on the /16 route whose prefix has non-zero low bits.

- Optional: I was surprised by: how little code a correct router needs
  once the link layer is abstracted away behind NetworkInterface.

- Optional: I'm not sure about: whether real deployment would prefer a
  compressed trie over the linear scan at this table size.

- Optional: I think you could make this lab better by: shipping a unit
  test for prefix matching alone, so the trickiest helper can be
  validated before the full network simulation.
