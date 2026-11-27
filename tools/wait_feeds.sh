#!/bin/bash
for i in {1..40}; do
  grep -q FEEDS_DONE_RC ~/lx2160a/feeds_update.log && break
  sleep 15
done
tail -4 ~/lx2160a/feeds_update.log
echo === feeds dirs ===
ls ~/lx2160a/openwrt/feeds
echo === argon in luci? ===
ls ~/lx2160a/openwrt/feeds/luci/themes 2>/dev/null
grep -rl "luci-theme-argon" ~/lx2160a/openwrt/feeds/*/ 2>/dev/null | head -3
