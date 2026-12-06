Checkpoint 7 Writeup
====================

My name: 伍凯锴
My SUNet ID: [redacted]
Lab partner: one classmate.
Time spent: about 4 hours initially; later setup time was not recorded.

I used AI assistance to prepare scripts, review results, and write this
report.

Solo portion
------------

The starter apps are tcp_eth_udp (host) and fun_router (router). Two
host/router pairs completed a loopback TCP conversation, exchanged
hello-from-client and hello-from-server, and closed cleanly.

The solo download contained 1,048,576 bytes and matched the source SHA-256:

    b13e6e6f1225a5baf28507aa980dc73219f4d790dd3a8646403f1e4a90b9b173

The new Ubuntu 24.04 machine also passed 36 offline core tests and its own
solo message/file tests. GCC 13 used -Wno-error=dangling-reference for a
warning in the supplied router app; no protocol source changes were needed for
these integration tests.

Group portion
-------------

Scope: both computers ran copies of my existing implementation. This verifies
cross-machine operation of one implementation; interoperability with an
independently written implementation was not tested.

On 2026-12-05, the Windows addresses were 192.168.0.101 and 192.168.0.109.
Each computer ran its own host and router in WSL NAT mode. Windows UDP
forwarders on ports 3012 and 3022 passed peer frames into WSL. The relay
firewall rule was restricted to the other computer.

With .109 as server and .101 as client, both exchanged the expected messages
and confirmed clean TCP shutdown. After swapping client/server roles, both
message directions and clean shutdown passed again.

Both server-to-client file downloads contained 1,048,576 bytes. The client
checked the SHA-256 printed by that run's server, and both endpoints reported
clean TCP shutdown. The observed digests were:

192.168.0.109 -> 192.168.0.101:
    1df2058914930062cc5727c3f2db06672f37e7d174ed5e753f4e7aac75a68450

192.168.0.101 -> 192.168.0.109:
    bb62ae8cf2840077f4ba6c5c38ec44b4640107113f9e584d748cdf42ddd24578

The direct UDP attempt first timed out. Mirrored mode failed to start and was
undone; the final successful transport used NAT and Windows UDP forwarding. No
additional TCP, ARP, or router source changes were made.

These results were checked from both terminal outputs. Raw session logs are
being retained separately; the two Windows relay windows should be stopped
with Ctrl+C after evidence collection.

Creative portion
----------------

The earlier loopback creative test added a third router through 10.1.0.0/24
and 10.2.0.0/24. Its 1 MiB download matched the solo digest. The forward
packet arrived at the three routers with TTL 128, 127, and 126.
