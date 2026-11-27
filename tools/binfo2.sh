#!/bin/sh
cat /etc/board.d/02_network
echo ===99===
head -30 /etc/board.d/99-default_network
echo ===JSON-FILES===
ls -la /tmp/board.json /run/board.json /var/state 2>/dev/null | head -6
