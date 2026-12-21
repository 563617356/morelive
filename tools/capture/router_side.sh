#!/bin/sh
# 路由器侧准备脚本（placeholders only，不含任何口令与真实 IP）
# 用法：把 <ROUTER_IP> 换成路由器 LAN 地址后，在路由器上以 root 执行
# 还原请见 docs/CAPTURE_PLAYBOOK.md 第 5 节

ROUTER_IP="<ROUTER_IP>"
TARGET_HOST="mp.ebanma.com"

# 1) DNS 劫持（仅目标域名）
printf 'address=/%s/%s\n' "$TARGET_HOST" "$ROUTER_IP" > /etc/dnsmasq.d/zz-mitm.conf
/etc/init.d/dnsmasq restart
nslookup "$TARGET_HOST" 127.0.0.1

# 2) 暴露 443，转发到 SSH 反向隧道口 9443
socat TCP-LISTEN:443,bind="$ROUTER_IP",reuseaddr,fork TCP:127.0.0.1:9443 &
echo $! > /tmp/socat-mitm.pid

# 3) 还原（抓完后执行）
#   rm -f /etc/dnsmasq.d/zz-mitm.conf && /etc/init.d/dnsmasq restart
#   kill $(cat /tmp/socat-mitm.pid) && rm -f /tmp/socat-mitm.pid
