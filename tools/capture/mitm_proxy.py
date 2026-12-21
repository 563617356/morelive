#!/usr/bin/env python3
"""LAN 协作式 MITM 抓包代理（脱敏版，随仓库公开）。

用途：在 iPhone 无法简单导入新根证书 / App 带证书锁排查成本高时，复用
「iPhone 已经信任的根 CA」（例如 wlocop 自签 Root CA）给目标域名现场签发
叶子证书，在路由器侧把目标域名劫持到本机，终止 TLS 后记录完整请求 / 响应，
再经 DoH 解析真实上游 IP 回源（绕开路由器 fake-ip 类透明代理）。

完整流程见 docs/CAPTURE_PLAYBOOK.md 。本脚本不含任何 token / 私钥 / 内网地址，
CA 证书与私钥由使用者自己放在本目录（ca.crt / ca.key，切勿提交）。

用法:
    python mitm_proxy.py [--port 443] [--host 0.0.0.0] [--san-ip 192.168.5.10]

依赖: cryptography
"""
import argparse, datetime, gzip, http.client, json, os, socket, ssl, sys, threading, time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

BASE = os.path.dirname(os.path.abspath(__file__))
CA_CRT = os.path.join(BASE, 'ca.crt')
CA_KEY = os.path.join(BASE, 'ca.key')
LEAF_CRT = os.path.join(BASE, 'leaf.crt')
LEAF_KEY = os.path.join(BASE, 'leaf.key')
CAPDIR = os.path.join(BASE, 'captures')
os.makedirs(CAPDIR, exist_ok=True)

# 需要拦截的目标域名（按需增减）；通配符交给证书 SAN，DNS 劫持按具体域名配置
SAN_DOMAINS = [
    'mp.ebanma.com', 'ebanma.com', '*.ebanma.com',
    '*.saicmotor.com',
    '*.saicmgt.com', '*.saicmg.com', '*.roewe.com.cn', '*.zebred.com',
]
# 额外写入 SAN 的 IP（可选，--san-ip 传入，逗号分隔）
SAN_IPS = []

_lock = threading.Lock()
_seq = [0]
_upstream_cache = {}


def log(msg):
    print(f'[{time.strftime("%H:%M:%S")}] {msg}', flush=True)


def make_leaf():
    from cryptography import x509
    from cryptography.x509.oid import NameOID, ExtendedKeyUsageOID
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import rsa
    import ipaddress

    now = datetime.datetime.now(datetime.timezone.utc)
    ca_cert = x509.load_pem_x509_certificate(open(CA_CRT, 'rb').read())
    ca_key = serialization.load_pem_private_key(open(CA_KEY, 'rb').read(), password=None)

    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    subject = x509.Name([x509.NameAttribute(NameOID.ORGANIZATION_NAME, 'capture-lab'),
                         x509.NameAttribute(NameOID.COMMON_NAME, SAN_DOMAINS[0])])
    san = [x509.DNSName(d) for d in SAN_DOMAINS] + [x509.IPAddress(ipaddress.ip_address(i)) for i in SAN_IPS]
    # 叶子必须同时带 SKI 与 AKI，否则 iOS / OpenSSL 会以「证书链不完整」拒绝
    try:
        ca_ski = ca_cert.extensions.get_extension_for_class(x509.SubjectKeyIdentifier).value.digest
    except Exception:
        ca_ski = x509.SubjectKeyIdentifier.from_public_key(ca_cert.public_key()).digest
    cert = (x509.CertificateBuilder()
            .subject_name(subject)
            .issuer_name(ca_cert.subject)
            .public_key(key.public_key())
            .serial_number(x509.random_serial_number())
            .not_valid_before(now - datetime.timedelta(days=1))
            .not_valid_after(now + datetime.timedelta(days=800))
            .add_extension(x509.SubjectAlternativeName(san), critical=False)
            .add_extension(x509.SubjectKeyIdentifier.from_public_key(key.public_key()), critical=False)
            .add_extension(x509.AuthorityKeyIdentifier.from_issuer_subject_key_identifier(
                x509.SubjectKeyIdentifier(ca_ski)), critical=False)
            .add_extension(x509.BasicConstraints(ca=False, path_length=None), critical=True)
            .add_extension(x509.KeyUsage(digital_signature=True, key_encipherment=True, content_commitment=False,
                                         data_encipherment=False, key_agreement=False, key_cert_sign=False,
                                         crl_sign=False, encipher_only=False, decipher_only=False), critical=True)
            .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH]), critical=False)
            .sign(ca_key, hashes.SHA256()))
    open(LEAF_CRT, 'wb').write(cert.public_bytes(serialization.Encoding.PEM))
    open(LEAF_KEY, 'wb').write(key.private_bytes(serialization.Encoding.PEM,
                                                 serialization.PrivateFormat.TraditionalOpenSSL,
                                                 serialization.NoEncryption()))
    log(f'leaf cert generated, valid to {cert.not_valid_after_utc.date()}')


def ensure_leaf():
    if os.path.exists(LEAF_CRT) and os.path.exists(LEAF_KEY):
        try:
            from cryptography import x509
            c = x509.load_pem_x509_certificate(open(LEAF_CRT, 'rb').read())
            if c.not_valid_after_utc - datetime.datetime.now(datetime.timezone.utc) > datetime.timedelta(days=30):
                return
        except Exception:
            pass
    make_leaf()


def _is_ipv4(s):
    try:
        socket.inet_aton(s)
        return s.count('.') == 3
    except OSError:
        return False


def doh_resolve(name):
    """用公共 DoH 解析真实上游 IP，避免被路由器 DNS / fake-ip 影响。"""
    for url in [f'https://dns.alidns.com/resolve?name={name}&type=1',
                f'https://doh.pub/dns-query?name={name}&type=A']:
        try:
            req = urllib.request.Request(url, headers={'accept': 'application/dns-json', 'User-Agent': 'curl/8'})
            d = json.load(urllib.request.urlopen(req, timeout=6))
            ips = [a['data'] for a in d.get('Answer', []) if a.get('type') == 1 and _is_ipv4(a['data'])]
            if ips:
                return ips
        except Exception as e:
            log(f'DoH {url.split("/")[2]} fail: {e!r}')
    return []


def resolve_upstream(host):
    now = time.time()
    with _lock:
        c = _upstream_cache.get(host)
        if c and now - c[1] < 300:
            return c[0]
    ips = doh_resolve(host)
    if not ips:
        try:
            ips = [ai[4][0] for ai in socket.getaddrinfo(host, 443, socket.AF_INET)]
        except Exception as e:
            log(f'resolve {host} failed: {e!r}')
    if ips:
        with _lock:
            _upstream_cache[host] = (ips, now)
    return ips


HOP = {'connection', 'proxy-connection', 'keep-alive', 'transfer-encoding', 'te', 'trailer', 'upgrade'}


def read_body(rfile, headers):
    te = (headers.get('Transfer-Encoding') or '').lower()
    if 'chunked' in te:
        out = b''
        while True:
            line = rfile.readline().strip()
            if not line:
                break
            try:
                n = int(line.split(b';')[0], 16)
            except ValueError:
                break
            if n == 0:
                while True:
                    t = rfile.readline()
                    if t in (b'\r\n', b'\n', b''):
                        break
                break
            out += rfile.read(n)
            rfile.readline()
        return out
    cl = headers.get('Content-Length')
    if cl:
        try:
            return rfile.read(int(cl))
        except ValueError:
            pass
    return b''


def to_text(b):
    if not b:
        return ''
    try:
        return b.decode('utf-8')
    except Exception:
        return f'<binary {len(b)} bytes>'


def next_seq():
    with _lock:
        _seq[0] += 1
        return _seq[0]


class Handler(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    server_version = 'nginx'
    sys_version = ''

    def log_message(self, fmt, *args):
        pass

    def do_CONNECT(self):
        # 不代理 CONNECT：iPhone 经 DNS 劫持直连进来，不是显式代理模式
        self.send_error(405, 'CONNECT not supported')

    def _any(self):
        sid = next_seq()
        host = (self.headers.get('Host') or '').split(':')[0]
        length = int(self.headers.get('Content-Length') or 0)
        body = read_body(self.rfile, self.headers) if length or 'Transfer-Encoding' in (self.headers.get('Transfer-Encoding') or '') else b''
        if not body and length:
            body = self.rfile.read(length)

        rec = {
            'seq': sid, 'time': time.strftime('%Y-%m-%d %H:%M:%S'),
            'method': self.command, 'host': host, 'path': self.path,
            'tls': getattr(self.connection, '_mg_tls', ''),
            'req_headers': dict(self.headers.items()),
            'req_body': to_text(body),
        }
        # 转发上游
        status, resp_headers, resp_body = 502, {}, b''
        try:
            status, resp_headers, resp_body = self._forward(host, body)
        except Exception as e:
            log(f'#{sid} {self.command} {host}{self.path} UPSTREAM ERROR {e!r}')
            rec['error'] = repr(e)

        rec['resp_status'] = status
        rec['resp_headers'] = {k: v for k, v in resp_headers.items()}
        rt = resp_body
        enc = (resp_headers.get('Content-Encoding') or '').lower()
        if enc == 'gzip':
            try:
                rt = gzip.decompress(resp_body)
            except Exception:
                pass
        rec['resp_body'] = to_text(rt)

        with _lock:
            with open(os.path.join(CAPDIR, f'{sid:04d}_{self.command}_{host}{self.path.split("?")[0][:60]}.json'.replace('/', '_')), 'w', encoding='utf-8') as f:
                json.dump(rec, f, ensure_ascii=False, indent=1)
            with open(os.path.join(CAPDIR, 'requests.log'), 'a', encoding='utf-8') as f:
                f.write(f'#{sid:04d} {rec["time"]} {self.command} https://{host}{self.path} -> {status} req={len(body)}B resp={len(resp_body)}B\n')

        log(f'#{sid} {self.command} https://{host}{self.path[:110]} -> {status} req={len(body)}B resp={len(resp_body)}B')

        # 回写客户端
        try:
            self.send_response_only(status)
            for k, v in resp_headers.items():
                if k.lower() in HOP or k.lower() == 'content-length':
                    continue
                self.send_header(k, v)
            self.send_header('Content-Length', str(len(resp_body)))
            self.send_header('Connection', 'close')
            self.end_headers()
            if self.command != 'HEAD':
                self.wfile.write(resp_body)
            self.wfile.flush()
        except Exception as e:
            log(f'#{sid} write client failed: {e!r}')
        self.close_connection = True

    do_GET = do_POST = do_PUT = do_DELETE = do_PATCH = do_HEAD = do_OPTIONS = _any

    def _forward(self, host, body):
        if not host:
            return 400, {}, b'missing host'
        ips = resolve_upstream(host)
        if not ips:
            return 502, {}, b'upstream resolve failed'
        ctx = ssl.create_default_context()
        last_err = None
        for ip in ips:
            try:
                raw = socket.create_connection((ip, 443), timeout=15)
                tls = ctx.wrap_socket(raw, server_hostname=host)
                conn = http.client.HTTPConnection(host, 443, timeout=20)
                conn.sock = tls
                hdrs = {}
                for k, v in self.headers.items():
                    if k.lower() in HOP or k.lower() == 'content-length':
                        continue
                    hdrs[k] = v
                if body or self.command in ('POST', 'PUT', 'PATCH'):
                    hdrs['Content-Length'] = str(len(body))
                conn.request(self.command, self.path, body=body if body or self.command in ('POST', 'PUT', 'PATCH') else None, headers=hdrs)
                resp = conn.getresponse()
                data = resp.read()
                rh = {k: v for k, v in resp.getheaders()}
                conn.close()
                return resp.status, rh, data
            except Exception as e:
                last_err = e
                continue
        raise last_err if last_err else RuntimeError('upstream failed')


class Server(ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def main():
    global SAN_IPS
    ap = argparse.ArgumentParser()
    ap.add_argument('--port', type=int, default=443)
    ap.add_argument('--host', default='0.0.0.0')
    ap.add_argument('--san-ip', default='', help='额外写入叶子证书 SAN 的 IP，逗号分隔，可留空')
    args = ap.parse_args()
    SAN_IPS = [x.strip() for x in args.san_ip.split(',') if x.strip()]
    if not (os.path.exists(CA_CRT) and os.path.exists(CA_KEY)):
        sys.exit(f'missing CA files: put your trusted Root CA cert/key at {CA_CRT} / {CA_KEY}')
    ensure_leaf()
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(LEAF_CRT, LEAF_KEY)
    ctx.set_alpn_protocols(['http/1.1'])
    try:
        ctx.minimum_version = ssl.TLSVersion.TLSv1_2
    except Exception:
        pass
    httpd = Server((args.host, args.port), Handler)
    httpd.socket = ctx.wrap_socket(httpd.socket, server_side=True)
    log(f'capture proxy listening on {args.host}:{args.port}  (leaf signed by local Root CA)')
    httpd.serve_forever()


if __name__ == '__main__':
    main()
