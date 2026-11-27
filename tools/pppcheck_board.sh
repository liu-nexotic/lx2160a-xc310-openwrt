#!/bin/sh
echo "=== pppd plugins ==="
ls -la /usr/lib/pppd/ 2>/dev/null
ls -la /usr/lib/pppd/*/ 2>/dev/null
echo "=== pppd version/help pppoe ==="
/usr/sbin/pppd --version 2>&1 | head -2
echo "=== uci network pppoe ==="
uci show network 2>/dev/null | grep -iE 'pppoe|proto|username|device|ifname|wan' | head -40
echo "=== /etc/config/network ==="
cat /etc/config/network 2>/dev/null
echo "=== existing pppoe netdeves ==="
ip -br link show 2>/dev/null | grep -i pppoe
