#!/usr/bin/env python3
"""Run one side of the Checkpoint 7 lab with the split starter apps."""

import argparse
import hashlib
import ipaddress
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time


FILE_BYTES = 1024 * 1024
TEST_TIMEOUT = 180
MESSAGES = {"client": b"hello-from-client\n", "server": b"hello-from-server\n"}


def app_commands(role, peer_ip, apps_dir):
    if role == "client":
        router_args = [
            "interface:host_side:192.168.0.1:3011:127.0.0.1:3001",
            f"interface:internet_side:10.0.0.192:3012:{peer_ip}:3022",
            "route:192.168.0.0:16:host_side",
            "route:10.0.0.0:8:internet_side",
            "route:172.16.0.0:12:internet_side:10.0.0.172",
        ]
        host_args = [
            "client", "3001", "127.0.0.1:3011",
            "192.168.0.1", "192.168.0.50", "172.16.0.100:1234",
        ]
    else:
        router_args = [
            "interface:host_side:172.16.0.1:3021:127.0.0.1:3000",
            f"interface:internet_side:10.0.0.172:3022:{peer_ip}:3012",
            "route:172.16.0.0:12:host_side",
            "route:10.0.0.0:8:internet_side",
            "route:192.168.0.0:16:internet_side:10.0.0.192",
        ]
        host_args = ["server", "3000", "172.16.0.1", "172.16.0.100:1234"]
    return [str(apps_dir / "fun_router"), *router_args], [
        str(apps_dir / "tcp_eth_udp"), *host_args
    ]


def wait_for_router(router, log, last_route):
    deadline = time.monotonic() + 5
    prefix = last_route.split(":")[1:3]
    ready = f"adding route {prefix[0]}/{prefix[1]}".encode()
    while time.monotonic() < deadline:
        if router.poll() is not None:
            raise RuntimeError(f"路由器提前退出，查看 {log}")
        if ready in log.read_bytes():
            return
        time.sleep(0.05)
    raise RuntimeError(f"路由器启动超时，查看 {log}")


def exchange(router_cmd, host_cmd, sent, received, logs):
    router_log = logs / "router.log"
    host_log = logs / "host.log"
    router = None
    try:
        with router_log.open("wb") as route_errors:
            router = subprocess.Popen(
                router_cmd, stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL, stderr=route_errors,
            )
            wait_for_router(router, router_log, router_cmd[-1])
            with sent.open("rb") as data_in, received.open("wb") as data_out, \
                    host_log.open("wb") as host_errors:
                host = subprocess.run(
                    host_cmd, stdin=data_in, stdout=data_out, stderr=host_errors,
                    timeout=TEST_TIMEOUT, check=False,
                )
            if host.returncode != 0:
                raise RuntimeError(f"主机退出码 {host.returncode}，查看 {host_log}")
            if b"TCP connection finished cleanly." not in host_log.read_bytes():
                raise RuntimeError(f"日志未确认 TCP 正常关闭，查看 {host_log}")
            if router.poll() is not None:
                raise RuntimeError(f"路由器在测试中退出，查看 {router_log}")
    finally:
        if router is not None and router.poll() is None:
            router.terminate()
            try:
                router.wait(timeout=3)
            except subprocess.TimeoutExpired:
                router.kill()
                router.wait()


def verify(args, received):
    if args.mode == "chat":
        peer_role = "server" if args.role == "client" else "client"
        if received.read_bytes() != MESSAGES[peer_role]:
            raise RuntimeError(f"收到的短消息与预期不同，查看 {received}")
        print(f"收到 {MESSAGES[peer_role].decode().strip()}，TCP 正常关闭。")
    elif args.role == "client":
        size = received.stat().st_size
        if size != FILE_BYTES:
            raise RuntimeError(f"收到 {size} 字节，预期 {FILE_BYTES} 字节。")
        actual = hashlib.sha256(received.read_bytes()).hexdigest()
        if actual != args.sha256.lower():
            raise RuntimeError(f"SHA-256 不一致，接收端哈希为 {actual}")
        print(f"收到 {size} 字节，SHA-256 一致，TCP 正常关闭。")
        print(f"SHA-256 {actual}")
    else:
        if received.stat().st_size:
            raise RuntimeError(f"文件测试收到意外的反向数据，查看 {received}")
        print("服务端发送结束，TCP 正常关闭。以客户端的长度和哈希校验为准。")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("role", choices=("server", "client"))
    parser.add_argument("mode", choices=("chat", "file"))
    parser.add_argument("peer_ip", type=ipaddress.IPv4Address)
    parser.add_argument("--sha256", help="服务端本轮打印的 SHA-256，文件客户端必填")
    parser.add_argument("--apps-dir", type=Path, help="包含两个已编译程序的目录")
    args = parser.parse_args()
    if args.role == "client" and args.mode == "file":
        if not re.fullmatch(r"[0-9a-fA-F]{64}", args.sha256 or ""):
            parser.error("文件客户端需要 --sha256 和服务端本轮打印的 64 位十六进制哈希。")
    elif args.sha256 is not None:
        parser.error("--sha256 仅用于文件客户端。")
    candidates = [args.apps_dir] if args.apps_dir else [
        Path("build/wsl/apps"), Path("build/apps")
    ]
    for apps_dir in candidates:
        if all(os.access(apps_dir / name, os.X_OK)
               for name in ("fun_router", "tcp_eth_udp")):
            break
    else:
        parser.error("找不到两个已编译程序。请在 Check7 仓库运行或指定 --apps-dir。")

    router_cmd, host_cmd = app_commands(args.role, args.peer_ip, apps_dir.resolve())
    evidence = Path(tempfile.mkdtemp(prefix=f"check7-{args.role}-{args.mode}-"))
    sent, received = evidence / "sent.bin", evidence / "received.bin"
    print(f"记录目录 {evidence}", flush=True)
    try:
        if args.mode == "chat":
            sent.write_bytes(MESSAGES[args.role])
        elif args.role == "server":
            payload = os.urandom(FILE_BYTES)
            sent.write_bytes(payload)
            print(f"发送文件 {FILE_BYTES} 字节", flush=True)
            print(f"SHA-256 {hashlib.sha256(payload).hexdigest()}", flush=True)
        else:
            sent.touch()
        if args.role == "server":
            print(f"请启动客户端。等待时限 {TEST_TIMEOUT} 秒。", flush=True)
        exchange(router_cmd, host_cmd, sent, received, evidence)
        verify(args, received)
    except subprocess.TimeoutExpired:
        parser.exit(1, f"主机等待超时。请检查双方角色和 UDP 连通性。日志 {evidence}\n")
    except (OSError, RuntimeError) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
