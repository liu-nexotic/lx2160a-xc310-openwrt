#!/bin/bash
ls /dev/ttyUSB*
for d in 0 1 2 3; do
  [ -e /dev/ttyUSB$d ] || continue
  stty -F /dev/ttyUSB$d 115200 raw -echo 2>/dev/null
  exec 3<>/dev/ttyUSB$d
  printf '\r' >&3
  sleep 1
  OUT=$(timeout 2 cat <&3 | head -c 60)
  exec 3<&-
  echo "ttyUSB$d => [$OUT]"
done
