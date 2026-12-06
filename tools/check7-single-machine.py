#!/usr/bin/env python3
"""Validate the host/router apps on loopback without killing unrelated processes."""
import argparse
from contextlib import ExitStack
import hashlib
import os
from pathlib import Path
import subprocess
import tempfile
import time

from group7 import app_commands, wait_for_router


def stop_owned(processes):
    for process in reversed(processes):
        if process.poll() is None:
            process.terminate()
    for process in reversed(processes):
        try:
            process.wait(timeout=3)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()


def wait_for_server(process, log):
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        if process.poll() is not None:
            raise RuntimeError('Server exited during startup: ' + str(log))
        if b'listening for incoming connection' in log.read_bytes():
            return
        time.sleep(0.05)
    raise RuntimeError('Server did not become ready: ' + str(log))


def exchange(directory, apps, server_data, client_data):
    directory.mkdir()
    owned = []
    with ExitStack() as handles:
        try:
            for role in ('client', 'server'):
                router, _ = app_commands(role, '127.0.0.1', apps)
                log = directory / (role + '-router.log')
                stream = handles.enter_context(log.open('wb'))
                process = subprocess.Popen(router, stdin=subprocess.DEVNULL,
                                           stdout=subprocess.DEVNULL, stderr=stream)
                owned.append(process)
                wait_for_router(process, log, router[-1])
            hosts = []
            for role, payload in (('server', server_data), ('client', client_data)):
                if role == 'client':
                    wait_for_server(hosts[0], directory / 'server-host.log')
                (directory / (role + '-sent.bin')).write_bytes(payload)
                data_in = handles.enter_context((directory / (role + '-sent.bin')).open('rb'))
                data_out = handles.enter_context((directory / (role + '-received.bin')).open('wb'))
                errors = handles.enter_context((directory / (role + '-host.log')).open('wb'))
                _, host = app_commands(role, '127.0.0.1', apps)
                process = subprocess.Popen(host, stdin=data_in, stdout=data_out, stderr=errors)
                owned.append(process)
                hosts.append(process)
            deadline = time.monotonic() + 180
            while any(process.poll() is None for process in hosts):
                if any(process.poll() is not None for process in owned[:2]):
                    raise RuntimeError('A router exited; inspect ' + str(directory))
                if any(process.poll() not in (None, 0) for process in hosts):
                    raise RuntimeError('A host failed; inspect ' + str(directory))
                if time.monotonic() > deadline:
                    raise RuntimeError('Solo exchange timed out; inspect ' + str(directory))
                time.sleep(0.05)
            if any(process.returncode != 0 for process in hosts):
                raise RuntimeError('Host exit status was not zero; inspect ' + str(directory))
        finally:
            stop_owned(owned)
    for role in ('client', 'server'):
        if b'TCP connection finished cleanly.' not in (directory / (role + '-host.log')).read_bytes():
            raise RuntimeError('Clean TCP close not confirmed; inspect ' + str(directory))
    if (directory / 'client-received.bin').read_bytes() != server_data:
        raise RuntimeError('Client received different bytes; inspect ' + str(directory))
    if (directory / 'server-received.bin').read_bytes() != client_data:
        raise RuntimeError('Server received different bytes; inspect ' + str(directory))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apps-dir', type=Path,
                        default=Path(__file__).resolve().parent / 'build/group7/apps')
    args = parser.parse_args()
    apps = args.apps_dir.resolve()
    if not all(os.access(apps / name, os.X_OK) for name in ('fun_router', 'tcp_eth_udp')):
        parser.exit(1, 'Build the apps first: python3 setup-newpc.py\n')
    runs = Path(__file__).resolve().parent / 'runs'
    runs.mkdir(exist_ok=True)
    result = Path(tempfile.mkdtemp(prefix='solo-', dir=runs))
    print('SOLO_LOGS=' + str(result), flush=True)
    try:
        exchange(result / 'chat', apps, b'hello-from-server\n', b'hello-from-client\n')
        print('PASS: handshake, both message directions, and clean TCP shutdown.', flush=True)
        payload = os.urandom(1048576)
        exchange(result / 'file', apps, payload, b'')
        digest = hashlib.sha256(payload).hexdigest()
        (result / 'summary.txt').write_text(
            'SOLO=PASS\nFILE_BYTES=1048576\nSHA256=' + digest + '\nGROUP=NOT_TESTED\n',
            encoding='utf-8')
        print('PASS: 1048576 bytes received; matching SHA256=' + digest, flush=True)
        print('SOLO=PASS. This run used two copies on one computer.', flush=True)
    except (OSError, RuntimeError) as error:
        parser.exit(1, str(error) + '\n')
    except KeyboardInterrupt:
        parser.exit(130, 'Solo validation interrupted; its own child processes were stopped.\n')


if __name__ == '__main__':
    main()
