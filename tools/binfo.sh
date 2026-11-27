#!/bin/sh
ls /etc/board.d/ /etc/board.2/armsr 2>/dev/null
cat /etc/board.d/* 2>/dev/null | head -20
echo ===WAN===
grep -A5 "config interface .wan" /etc/config/network
echo ===BOARDJSON===
cat /tmp/board.json 2>/dev/null | head -c 400
