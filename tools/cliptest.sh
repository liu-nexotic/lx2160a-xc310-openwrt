#!/bin/sh
ip netns del ns1 2>/dev/null
ip netns del ns2 2>/dev/null
ip link del veth1a 2>/dev/null
ip link del veth2a 2>/dev/null
ovs-vsctl del-br br0 2>/dev/null
echo CLEANUP_DONE
pgrep -a ovs
