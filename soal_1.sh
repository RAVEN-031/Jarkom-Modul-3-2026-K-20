#!/bin/sh
# jichi: router bootstrap (runs at boot)
set -e

# IPv4 forwarding
sysctl -w net.ipv4.ip_forward=1
grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf 2>/dev/null || \
    echo 'net.ipv4.ip_forward=1' >> /etc/sysctl.conf

# DNS resolver
grep -q '192.168.122.1' /etc/resolv.conf 2>/dev/null || \
    echo 'nameserver 192.168.122.1' >> /etc/resolv.conf

# source-NAT toward the NAT uplink (always install on boot, non-fatal)
apt-get update -qq && apt-get install -y -qq iptables || \
    echo "WARN: iptables install failed this boot (no uplink yet?)"
if command -v iptables >/dev/null 2>&1; then
    iptables -t nat -C POSTROUTING -o eth0 -j MASQUERADE 2>/dev/null || \
        iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
fi
