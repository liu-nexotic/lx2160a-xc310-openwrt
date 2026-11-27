#!/bin/bash
set -e
cd ~/lx2160a/openwrt
export http_proxy=http://10.1.0.36:2092 https_proxy=http://10.1.0.36:2092
[ -d package/feeds ] && ls package/feeds | head -3
# 1) argon theme -> package/custom
mkdir -p package/custom
if [ ! -d package/custom/luci-theme-argon ]; then
  git clone --depth 1 https://github.com/jerrykuku/luci-theme-argon.git package/custom/luci-theme-argon
fi
# 2) kernel fragment append (idempotent)
FRAG=/mnt/c/Users/Administrator/Desktop/LX2160A/tools/dpaa2.fragment
CFG=target/linux/armsr/config-6.18
for line in $(grep -oE 'CONFIG_[A-Z0-9_]+' $FRAG | sort -u); do
  grep -q "^${line}=" $CFG || echo "$line=y" >> $CFG
done
tail -5 $CFG
