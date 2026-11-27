#!/bin/sh
mkdir -p /var/run/openvswitch /var/lock /etc/openvswitch
[ -f /etc/openvswitch/conf.db ] || ovsdb-tool create /etc/openvswitch/conf.db /usr/share/openvswitch/vswitch.ovsschema
pgrep ovsdb-server >/dev/null || ovsdb-server --detach --pidfile --log-file --remote=punix:/var/run/openvswitch/db.sock /etc/openvswitch/conf.db
sleep 1
pgrep ovs-vswitchd >/dev/null || ovs-vswitchd --detach --pidfile --log-file unix:/var/run/openvswitch/db.sock
sleep 1
ovs-vsctl show
