#!/bin/bash
# usage: sercmd.sh "<command>" [wait_secs]
# send command to /dev/ttyUSB0 (board shell), capture reply from boot log tail
LOG=/mnt/c/Users/Administrator/Desktop/LX2160A/work/boot-v3-20261009.log
W=${2:-2}
MARK=$(wc -c < "$LOG")
stty -F /dev/ttyUSB0 115200 raw -echo 2>/dev/null
printf '%s\n' "$1" > /dev/ttyUSB0
sleep "$W"
echo "=== ${W}s log (new ${W} sec) ==="
tail -c +$((MARK+1)) "$LOG"
