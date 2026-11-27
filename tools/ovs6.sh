#!/bin/sh
# XC310 OVS/OpenFlow IPv6 拦截验证（已实机验证 2026-10-09）
# 关键修正1：veth 不能两端都进 OVS 再移 netns，否则脱离 datapath、流量走内核直通。
#            正确拓扑：每边一条 veth 对，ns 侧留 ns、host 侧挂 OVS。
# 关键修正2：OpenFlow 匹配 IPv6 用 ipv6_src/ipv6_dst（nw_src 仅 IPv4）；
#            拦截去程用 ipv6_dst=<目的>；del-flows 会连 table0 默认流一起删，需保留 priority=0,NORMAL。
set -e
cleanup(){ ip netns del ns1 2>/dev/null; ip netns del ns2 2>/dev/null;
  ip link del veth1a 2>/dev/null; ip link del veth2a 2>/dev/null;
  ovs-vsctl del-br br0 2>/dev/null; }
cleanup || true

ip netns add ns1; ip netns add ns2
ip link add veth1a type veth peer name veth1b
ip link add veth2a type veth peer name veth2b
ip link set veth1a netns ns1; ip link set veth2a netns ns2
ip netns exec ns1 sh -c 'ip addr add fd01::2/64 dev veth1a; ip link set veth1a up; ip link set lo up'
ip netns exec ns2 sh -c 'ip addr add fd01::3/64 dev veth2a; ip link set veth2a up; ip link set lo up'
ip link set veth1b up; ip link set veth2b up

ovs-vsctl add-br br0
ovs-vsctl add-port br0 veth1b
ovs-vsctl add-port br0 veth2b
sleep 2
echo "== datapath ports =="; ovs-appctl dpctl/show | grep -iE 'port [0-9]'

echo "== baseline ping6 (expect 0% loss) =="
ip netns exec ns1 ping6 -c3 -W2 fd01::3 2>&1 | tail -1

echo "== install OpenFlow icmp6 drop to fd01::3 =="
ovs-ofctl add-flow br0 priority=100,icmp6,ipv6_dst=fd01::3,actions=drop
sleep 1
ip netns exec ns1 ping6 -c3 -W2 fd01::3 2>&1 | tail -1
echo "== hit counter =="
ovs-ofctl dump-flows br0 | grep 'priority=100'

echo "== remove drop, keep default NORMAL, recover =="
ovs-ofctl mod-flows br0 priority=100,icmp6,ipv6_dst=fd01::3,actions=NORMAL
ovs-ofctl del-flows br0 'priority=100' 2>/dev/null || true
ovs-ofctl dump-flows br0 | grep -q 'priority=0,' || ovs-ofctl add-flow br0 priority=0,actions=NORMAL
sleep 2
ip netns exec ns1 ping6 -c3 -W2 fd01::3 2>&1 | tail -1

echo "== megaflow dump (kernel datapath IPv6 match) =="
ovs-appctl dpctl/dump-flows type=ovs | grep -oE 'eth_type\(0x86dd\)[^,]*,ipv6\([^)]*\)' | head -3
echo OVS6_DONE
