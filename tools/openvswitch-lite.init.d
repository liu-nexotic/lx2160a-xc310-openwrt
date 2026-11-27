#!/bin/sh /etc/rc.common
# XC310 OVS 精简自启（实机验证 2026-10-09 二次重启自启通过）
# 修正记录：原 start_service()/stop_service() 无 USE_PROCD=1 → rc.common 不识别 → 改为传统 start()/stop()
#           原 insmod openvswitch 不解析依赖 → 改 modprobe（ko 已预装 /lib/modules/6.18.55 + depmod）
START=25

start() {
	mkdir -p /var/run/openvswitch /var/log/openvswitch /etc/openvswitch
	[ -f /etc/openvswitch/conf.db ] || \
		ovsdb-tool create /etc/openvswitch/conf.db /usr/share/openvswitch/vswitch.ovsschema
	modprobe openvswitch 2>/dev/null
	pgrep ovsdb-server >/dev/null || \
		ovsdb-server --detach --pidfile --log-file \
		--remote=punix:/var/run/openvswitch/db.sock /etc/openvswitch/conf.db
	sleep 1
	pgrep ovs-vswitchd >/dev/null || \
		ovs-vswitchd --detach --pidfile --log-file unix:/var/run/openvswitch/db.sock
	return 0
}

stop() {
	killall ovs-vswitchd ovsdb-server 2>/dev/null
	return 0
}
