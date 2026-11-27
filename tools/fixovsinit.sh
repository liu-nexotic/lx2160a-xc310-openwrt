#!/bin/sh
F=/etc/init.d/openvswitch-lite
grep -q 'USE_PROCD' $F || {
  sed -i 's/^start_service()/start()/' $F
  sed -i 's/^stop_service()/stop()/' $F
}
head -6 $F
echo ---
/etc/init.d/openvswitch-lite stop 2>/dev/null
sleep 1
/etc/init.d/openvswitch-lite start
sleep 3
echo PROCS:
pgrep -a ovs
ls -l /var/run/openvswitch/db.sock 2>&1
