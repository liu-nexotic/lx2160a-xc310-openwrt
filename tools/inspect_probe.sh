#!/bin/sh
echo "=== current ppp ==="
ip -br addr show 2>/dev/null | grep -i ppp
echo "=== pppd procs ==="
ps 2>/dev/null | grep -c '[p]ppd'
for i in 1 2 3 4 5 6; do
  [ -f /tmp/pppoe-probe/s$i.log ] || continue
  echo "===== s$i.log (tail 18) ====="
  tail -18 /tmp/pppoe-probe/s$i.log
done
