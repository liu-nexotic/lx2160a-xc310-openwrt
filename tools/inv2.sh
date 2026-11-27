#!/bin/bash
R=/tmp/ro
echo ===BOARD.D===
ls $R/etc/board.d/
echo ===CONFIG===
ls $R/etc/config/
echo ===NETCFG===
cat $R/etc/config/network 2>&1
echo ===95XC310===
cat $R/etc/uci-defaults/95-xc310 2>&1
echo ===APKDB===
ls $R/lib/apk/ $R/var/lib/apk/ 2>/dev/null
grep -i openvswitch $R/lib/apk/installed 2>/dev/null || true
echo ===OVSBIN===
ls $R/usr/sbin/ $R/usr/bin/ 2>/dev/null | grep -i '^ovs' | head
echo ===KO===
ls $R/lib/modules/6.18.55/*.ko | head -20
