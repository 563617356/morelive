#!/usr/bin/env python3
"""SSH 反向隧道：把路由器上的 127.0.0.1:9443 转发到本机 127.0.0.1:443 的抓包代理。

为什么要反向：dropbear 的 -R 远程转发只允许绑 loopback（gatewayports/AllowTcpForwarding 限制），
且 Windows 非管理员无法放行 443 入站。做法是：
    手机 -> 路由器 <LAN_IP>:443（socat）-> 路由器 127.0.0.1:9443 -> 本机 SSH 反向隧道 -> 本机 127.0.0.1:443
由本机主动外连路由器的 dropbear，全程不依赖 Windows 入站端口。

用法（口令不要写进仓库，用环境变量或 --password 传入）:
    set ROUTER_PASS=xxx   (Windows cmd)  /  export ROUTER_PASS=xxx  (bash)
    python tunnel.py --router 192.168.5.1 --user root

依赖: paramiko
"""
import argparse
import os
import select
import socket
import threading
import time

import paramiko

LISTEN_ADDR = '127.0.0.1'   # dropbear 只允许绑 loopback
LISTEN_PORT = 9443
LOCAL = ('127.0.0.1', 443)  # 本机 mitm_proxy.py 监听端口


def pipe(a, b):
    try:
        while True:
            r, _, _ = select.select([a, b], [], [], 60)
            if not r:
                continue
            for s in r:
                data = s.recv(65536)
                if not data:
                    return
                (b if s is a else a).sendall(data)
    except Exception:
        pass
    finally:
        for s in (a, b):
            try:
                s.close()
            except Exception:
                pass


def handle(chan, local):
    try:
        local_sock = socket.create_connection(local, timeout=5)
    except Exception as e:
        print(f'[tunnel] local connect failed: {e!r}', flush=True)
        chan.close()
        return
    threading.Thread(target=pipe, args=(chan, local_sock), daemon=True).start()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--router', default=os.environ.get('ROUTER_HOST', '192.168.5.1'))
    ap.add_argument('--user', default=os.environ.get('ROUTER_USER', 'root'))
    ap.add_argument('--password', default=os.environ.get('ROUTER_PASS', ''))
    ap.add_argument('--listen-port', type=int, default=LISTEN_PORT)
    ap.add_argument('--local-port', type=int, default=LOCAL[1])
    args = ap.parse_args()
    if not args.password:
        raise SystemExit('router password required: set ROUTER_PASS or pass --password')
    local = ('127.0.0.1', args.local_port)

    while True:
        try:
            c = paramiko.SSHClient()
            c.set_missing_host_key_policy(paramiko.AutoAddPolicy())
            c.connect(args.router, username=args.user, password=args.password,
                      timeout=10, look_for_keys=False, allow_agent=False)
            tr = c.get_transport()
            tr.set_keepalive(20)
            tr.request_port_forward(LISTEN_ADDR, args.listen_port)
            print(f'[tunnel] router {LISTEN_ADDR}:{args.listen_port} -> local {local[0]}:{local[1]} UP', flush=True)
            while True:
                chan = tr.accept(timeout=30)
                if chan is None:
                    if not tr.is_active():
                        raise RuntimeError('transport closed')
                    continue
                threading.Thread(target=handle, args=(chan, local), daemon=True).start()
        except Exception as e:
            print(f'[tunnel] error: {e!r}, retry in 3s', flush=True)
            time.sleep(3)


if __name__ == '__main__':
    main()
