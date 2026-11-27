#!/bin/sh
echo "== eth3 state =="
ip -br link show eth3
ifup lan1; sleep 3
ip -br addr show eth3
ip route | grep 100.1
echo "== firewall zones =="
uci show firewall | grep -E "zone.*name|network=|masq" | head -8
