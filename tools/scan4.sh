#!/bin/sh
echo "=== dpni.1 debugfs ==="
for f in /sys/kernel/debug/dpaa2-eth/dpni.1/*; do
  echo "-- $f"
  head -10 "$f"
done
echo "=== lynx-28g phy supported modes ==="
find /sys/kernel/debug/phy -maxdepth 2 | head -12
for d in /sys/kernel/debug/phy/*; do
  for s in "$d"/*supported* "$d"/mode; do
    [ -f "$s" ] && echo "$(basename $d)/$(basename $s): $(head -2 $s | tr "\n" " ")"
  done
done | head -20
