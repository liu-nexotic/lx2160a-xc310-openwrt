#!/bin/bash
echo MOUNTED:
mountpoint /tmp/ro || mount /dev/sde2 /tmp/ro
echo KO:
ls -l /tmp/ro/lib/modules/6.18.55/openvswitch.ko || echo absent
echo INIT:
cat /tmp/ro/etc/init.d/openvswitch-lite
echo DEPMOD-LINES:
strings /tmp/ro/lib/modules/6.18.55/modules.dep.bin 2>/dev/null | grep -c openvswitch || echo nodep
exit 0
