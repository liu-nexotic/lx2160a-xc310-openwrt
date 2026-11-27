#!/bin/bash
set -e
R=/tmp/ro
# 1) OVS init / rc links / config / uci-defaults
rm -f $R/etc/init.d/openvswitch $R/etc/init.d/openvswitch-lite
rm -f $R/etc/rc.d/S15openvswitch $R/etc/rc.d/S25openvswitch-lite
rm -f $R/etc/config/openvswitch
rm -f $R/etc/uci-defaults/95-xc310
find $R/etc/hotplug.d -iname '*openvswitch*' -o -iname '*ovs*' | xargs -r rm -f
# 2) userspace files
rm -rf $R/usr/share/openvswitch
rm -f $R/usr/bin/ovs-* $R/usr/bin/ovsdb-*
rm -f $R/usr/sbin/ovs-* $R/usr/sbin/ovsdb-*
rm -f $R/usr/lib/libofproto*.so* $R/usr/lib/libovsdb*.so* $R/usr/lib/libopenvswitch*.so*
rm -rf $R/usr/lib/python3*/site-packages/ovs $R/usr/lib/python3*/site-packages/ovsdbapp
# 3) apk db: drop openvswitch* records + dangling R refs
DB=$R/lib/apk/db/installed
awk '
/^P:/ { drop = ($0 ~ /^P:openvswitch/) }
/^R:/ { if ($2 ~ /^openvswitch/) next }
!drop { print }
' $DB > $DB.new && mv $DB.new $DB
# 4) firstboot network override: wan=eth0 dhcp / lan=br-lan eth3 static 100.1.0.1/24
cat > $R/etc/uci-defaults/96-xc310-net <<'EOF'
#!/bin/sh
# XC310 routing defaults (baked; fixes firstboot reset to plain default lan)
uci -q batch <<EOT
set network.wan.device='eth0'
set network.wan.proto='dhcp'
del network.wan.ip6assign
set network.lan.proto='static'
set network.lan.ipaddr='100.1.0.1'
set network.lan.netmask='255.255.255.0'
set network.lan.ip6assign='0'
del network.lan.device
add_list network.lan.device='eth3'
EOT
uci -q commit network
exit 0
EOF
chmod +x $R/etc/uci-defaults/96-xc310-net
echo ===AFTER===
grep -c openvswitch $DB || true
ls $R/etc/init.d/ | grep -i ovs || echo INIT-CLEAN
ls $R/usr/bin $R/usr/sbin 2>/dev/null | grep -i '^ovs' || echo BIN-CLEAN
cat $R/etc/uci-defaults/96-xc310-net | head -3
echo REMOVE_DONE
