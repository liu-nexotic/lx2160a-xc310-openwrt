#!/bin/sh
echo "=== DETEST NET STATE ==="
ip -br link show 2>/dev/null | grep -E 'enp|eth|mv|ppp'
echo "--- addrs ---"
ip -br addr show 2>/dev/null | grep -E 'enp|eth|ppp'
