# 路由器协作抓包流程（LAN 协作 MITM，脱敏版）

本仓库的 Live 数据源来自对原版 MG Live 2.3.1 的 HTTPS 抓包。iPhone 上装一个「新的」根证书描述文件再配合 Surge / Loon 仪表盘来做本可行，但当时 iPhone 上已经为 wloc 方案信任了自签 Root CA（wlocop 的 `ca`），于是改用下面这条**复用已信任 CA + 路由器 DNS 劫持**的链路：**手机不用改任何设置、不用装新证书、不用连代理**，只要在 Wi-Fi 下正常开 App 就能抓全。

本文只讲**可复用的流程**，并附本次（102 条请求）踩过的坑。文中所有 IP / 口令 / 路径均为占位符，**不含 token、VIN、车牌、userId、CA 私钥、路由器口令**。

> 适用边界：仅限抓取**你自己账号、自己设备**的流量用于协议学习与个人复刻；抓包前请确认已获授权，抓完务必还原路由器配置。

---

## 1. 链路拓扑

```
iPhone (MG Live)
   │  DNS: mp.ebanma.com -> <ROUTER_IP>   （路由器 dnsmasq 静态劫持）
   │  TCP 443 ──────────────────────────► 路由器 <ROUTER_IP>:443
   │                                          │ socat (fork)
   │                                          ▼
   │                                   路由器 127.0.0.1:9443
   │                                          │ SSH 反向端口转发（Windows 主动外连 dropbear）
   │                                          ▼
   │                                   本机 Windows 127.0.0.1:443
   │                                     mitm_proxy.py
   │                                      ├─ 用本地 Root CA 现场签叶子证书 → 终止 TLS（手机看到的是「可信」证书）
   │                                      ├─ 记录完整请求 / 响应 → captures/NNNN_*.json
   │                                      └─ DoH 解析真实上游 IP 直连回源（绕开 OpenClash fake-ip）
   ▼
mp.ebanma.com（真实服务器）
```

为什么长这样，而不是更简单的「手机 Wi-Fi 设代理」：

| 常规做法 | 为什么本次不用 |
|---|---|
| 手机 Wi-Fi 设置 HTTP 代理到本机 | App 只走 HTTPS，需要装代理 App 做 MITM 或在手机上信任新 CA；iOS 对用户安装的 CA 还有额外限制 |
| 手机上装 Clash 类工具 + 重写 | 需要能装 / 配置；且每次切换麻烦，用户手机上当前跑的是 wloc 的 VPN（split tunnel） |
| 在本机直接 `iptables` 劫持 | Windows 非管理员，且不想改本机网络栈 |

复用的关键资产：**iPhone 已经信任的 wlocop Root CA**（`/etc/wlocop/ca.crt` + `ca.key`，由路由器上的 `wlocop-ca.mobileconfig` 安装描述文件建立信任）。只要叶子证书由这把 CA 签发，iPhone 就认为 `mp.ebanma.com` 的证书合法，**无需任何交互**。

---

## 2. 前置条件

| 组件 | 要求 | 检查方式 |
|---|---|---|
| 路由器 | OpenWrt / ImmortalWrt 类固件，SSH（dropbear）可登录；有 `dnsmasq`、`socat`；`/etc/dnsmasq.d/` 被主配置 `conf-dir` 包含 | 路由器上 `ls /etc/dnsmasq.d/`、`which socat` |
| 路由器已有可信 CA | `/etc/wlocop/ca.crt` 与 `ca.key` 存在，且该 CA 已通过描述文件装到 iPhone 并「完全信任」 | 手机上 设置 → 通用 → 关于本机 → 证书信任设置 |
| 本机 | Python 3.9+，装了 `cryptography`、`paramiko`；可监听本地 443（非管理员在本机绑定高位/低位端口已实测可行） | `python -c "import cryptography, paramiko"` |
| 手机 | 连在路由器同一 LAN（Wi-Fi） | — |

> 若你的场景没有现成可信 CA：用任意自签 CA 都行，只要通过描述文件装到 iPhone 并在「证书信任设置」里打开完全信任即可；脚本不关心 CA 来源。
> **不要启动 wlocop 服务本身**（它会占用/接管 `gs-loc.apple.com` 相关链路），这里只借用它的 CA 文件。

---

## 3. 开启抓包（5 步）

以下命令中的 `<ROUTER_IP>`、`<ROUTER_PASS>` 等请替换为你的值。路由器侧命令可在 `ssh root@<ROUTER_IP>` 后执行，或直接用 `tools/capture/router_side.sh` 里的示例。

### 第 1 步 · 路由器：DNS 劫持目标域名

```sh
# 备份现有 dnsmasq 片段目录，便于还原
ls -la /etc/dnsmasq.d/ > /tmp/dnsmasq.d.list 2>/dev/null

# 写入临时劫持（只劫持目标域名，别写 /.*/ 全局劫持）
cat > /etc/dnsmasq.d/zz-mitm.conf <<'EOF'
address=/mp.ebanma.com/<ROUTER_IP>
EOF

# 重启 dnsmasq（SIGHUP 实测不生效，必须 restart）
/etc/init.d/dnsmasq restart

# 自测：应返回 <ROUTER_IP>
nslookup mp.ebanma.com 127.0.0.1
```

### 第 2 步 · 路由器：443 → 本机隧道口 的 socat

dropbear 的远程转发只能绑 `127.0.0.1`，所以用一个 socat 把「LAN 的 443」转到「路由器的 127.0.0.1:9443」：

```sh
socat TCP-LISTEN:443,bind=<ROUTER_IP>,reuseaddr,fork TCP:127.0.0.1:9443 &
echo $! > /tmp/socat-mitm.pid
```

### 第 3 步 · 路由器侧拷贝 CA 到本机（一次性）

```sh
# 在本机执行；不要提交到 git
scp root@<ROUTER_IP>:/etc/wlocop/ca.crt tools/capture/ca.crt
scp root@<ROUTER_IP>:/etc/wlocop/ca.key tools/capture/ca.key
```

### 第 4 步 · 本机：先起代理，再起反向隧道

两个终端（或两个后台进程），**顺序无所谓，但两者都起来后再动手机**：

```sh
cd tools/capture

# A. MITM 代理：默认监听 0.0.0.0:443，自动用 ca.crt/ca.key 签 leaf.crt/leaf.key
python mitm_proxy.py

# B. SSH 反向隧道：路由器 127.0.0.1:9443  ->  本机 127.0.0.1:443
export ROUTER_PASS='<ROUTER_PASS>'
python tunnel.py --router <ROUTER_IP> --user root
```

看到这两行就说明链路就绪：

```
[HH:MM:SS] leaf cert generated, valid to 2029-xx-xx
[HH:MM:SS] capture proxy listening on 0.0.0.0:443  (leaf signed by local Root CA)
[tunnel] router 127.0.0.1:9443 -> local 127.0.0.1:443 UP
```

### 第 5 步 · iPhone：像平时一样开 App

1. **先彻底杀掉 MG Live**（上滑关闭），再重新打开——避免复用旧的连接/缓存；
2. 如果第 1 次没任何请求进代理：关一下 Wi-Fi 再开（清 DNS 缓存）或等 30 秒重开 App；也可以先在 Safari 打开任意 `https://mp.ebanma.com/` 触发一次连接；
3. 进入目标页面做目标操作（本次：打开 App → 登录 → 爱车页 → 消息页 → 点一条消息 → 全部已读）；
4. 本机终端会实时滚动：`#12 GET https://mp.ebanma.com/app-mp/... -> 200`。

> 抓完整会话一次约 30–120 条请求；重开 App 会重新拉一轮初始化接口。

---

## 4. 采集产物与检索

```
tools/capture/captures/            # 仅存在于本机，已被 .gitignore 忽略
├── 0001_GET_mp.ebanma.com_app-mp_...json   # 单条：method/host/path/req_headers/req_body/resp_status/resp_headers/resp_body
├── ...
└── requests.log                            # 一行的索引：序号 时间 方法 URL 状态 请求/响应字节数
```

常用检索（**注意产物含 token，只在本机查看，不要外传 / 提交**）：

```sh
# 找某接口的全部请求
grep -l "getVehicleStatus" captures/*.json

# 看某条的请求头与响应（token 已脱敏后再看）
python -c "import json;d=json.load(open('captures/0001_XXX.json',encoding='utf-8'));print(d['req_headers']);print(d['resp_body'][:800])"

# 搜索某个错误码出现的位置
grep -l '"14751"' captures/*.json
```

写入本仓库的**只有脱敏样本**（见 `docs/LIVE_API.md` 与 `tools/capture/` 下无数据文件）；任何 `captures/`、`req_headers`、`resp_body`、CA 私钥都不得提交。

---

## 5. 关闭与还原（必做）

抓完立刻按顺序还原，**不要留劫持在路由器上**：

```sh
# ---- 路由器 ----
rm -f /etc/dnsmasq.d/zz-mitm.conf
/etc/init.d/dnsmasq restart
[ -f /tmp/socat-mitm.pid ] && kill $(cat /tmp/socat-mitm.pid) && rm -f /tmp/socat-mitm.pid
# 若 socat 是手起的可能没写 pid，保险起见：
# ps w | grep socat | grep -v grep && killall socat
# 自测：应恢复为真实公网 IP 或运营商的正常解析
nslookup mp.ebanma.com 127.0.0.1

# ---- 本机 ----
# Ctrl-C 停掉 mitm_proxy.py 与 tunnel.py
# 自检：443 / 9443 不应再有监听
netstat -ano | grep -E ':443 |:9443 ' | grep LISTEN
```

还原验收清单：

- [ ] 路由器 `/etc/dnsmasq.d/` 下不再有 `zz-mitm.conf`，`nslookup mp.ebanma.com` 不再指向 `<ROUTER_IP>`
- [ ] 路由器 `ps w | grep -E "socat|wlocop"` 无残留（`wlocop` 是你自己的服务，抓包期间本就不该起）
- [ ] 本机 443 / 9443 无 LISTEN
- [ ] 已经信任的 wlocop CA 与 `gs-loc.apple.com` 的劫持**保持原样不动**（那是 wloc 方案自身的配置，与本次抓包无关）

---

## 6. 踩坑记录（实测）

| # | 现象 | 原因 | 解法 |
|---|---|---|---|
| 1 | 路由器上 `-R 0.0.0.0:9443` 不生效，LAN 主机连不上 | dropbear 只允许远程转发绑 `127.0.0.1` | 隧道绑 loopback，再用 `socat` 把 `<ROUTER_IP>:443` 转进来 |
| 2 | 本机 443 入站被拒 | 当前用户非管理员，Windows 防火墙规则改不了 | 反过来由**本机主动外连**路由器做 SSH 反向转发，不经 Windows 入站 |
| 3 | 代理回源超时 / 解析到 `198.18.x.x` | 路由器 OpenClash 开了 fake-ip，连 DoH 域名都被劫持到 `198.18.91.184` | 上游解析改走公共 DoH（`dns.alidns.com` / `doh.pub`）拿真实 IP 直连，**不让回源流量走路由器 DNS** |
| 4 | iOS 报证书不受信任 / OpenSSL 报 chain 不完整 | 叶子证书缺少 `SubjectKeyIdentifier` / `AuthorityKeyIdentifier` | 重新签发叶子并补齐 SKI + AKI（见 `mitm_proxy.py` 的 `make_leaf`） |
| 5 | 改完 `zz-mitm.conf` 手机仍解析到旧地址 | `kill -HUP $(pidof dnsmasq)` 在该固件不生效 | `/etc/init.d/dnsmasq restart`，并让手机重连 Wi-Fi 清缓存 |
| 6 | 起了 `wlocop` 服务后链路异常 | `wlocop` 与 `gs-loc.apple.com` 劫持是一套东西，不是抓包所需 | 抓包**不启动 wlocop**，只从 `/etc/wlocop/` 拷走 CA 文件 |
| 7 | 代理日志一条请求都没有 | App 冷启动前已经建立的连接 / DNS 缓存 | 先杀 App 再开；重连 Wi-Fi；先在 Safari 打开目标域名预热 |
| 8 | 担心 App 有证书锁（原包静态分析可见 `SRPinningSecurityPolicy`） | — | 实测该 App 未对 `mp.ebanma.com` 做 pinning，叶子证书由系统信任的 CA 签发后 102 条请求全部 `200` |

---

## 7. 与仓库其他文件的关系

| 文件 | 说明 |
|---|---|
| `tools/capture/mitm_proxy.py` | 本次实际使用的 MITM 代理，已脱敏（去掉硬编码内网 IP，SAN IP 改为 `--san-ip` 参数，CA 由使用者自备） |
| `tools/capture/tunnel.py` | SSH 反向隧道，已脱敏（路由器地址 / 账号 / 口令改为 `--router/--user/--password` 或环境变量，**不再硬编码口令**） |
| `tools/capture/router_side.sh` | 路由器侧 DNS 劫持 + socat 的命令备忘（纯占位符） |
| `docs/LIVE_API.md` | 抓包得到的网关协议与字段映射（已脱敏） |
| `docs/PENDING_APIS.md` | 尚未抓到 / 需车主权限的接口与权限清单 |
