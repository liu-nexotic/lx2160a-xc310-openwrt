#!/bin/sh
echo "=== kernel ==="
uname -r
echo "=== modules dir ==="
K=$(uname -r)
ls /lib/modules/$K/ 2>/dev/null | head
echo "=== relevant kmods present? ==="
find /lib/modules/$K 2>/dev/null | grep -iE 'macvlan|macvtap|veth|dummy|8021q|bridge|pppoe|pppox' 
echo "=== try modprobe ==="
for m in macvlan veth dummy 8021q pppoe pppox; do
  modprobe $m 2>/dev/null && echo "modprobe $m OK" || echo "modprobe $m FAIL"
done
echo "=== lsmod ==="
lsmod 2>/dev/null | grep -iE 'macvlan|veth|dummy|8021q|pppox|pppoe|bridge'
echo "=== opkg? ==="
which opkg && opkg list-installed 2>/dev/null | grep -iE 'macvlan|veth|8021q|kmod'
