#!/bin/sh
echo "=== all links ==="
ip -br link show 2>/dev/null
echo "=== addrs ==="
ip -br addr show 2>/dev/null | grep -E 'eth|ppp|br-|vpp|vpc' 
echo "=== pppd count ==="
ps 2>/dev/null | grep -c '[p]ppd'
