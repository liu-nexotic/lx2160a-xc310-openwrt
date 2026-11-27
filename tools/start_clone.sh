#!/bin/bash
cd ~/lx2160a
nohup git clone --depth 1 https://git.openwrt.org/openwrt/openwrt.git openwrt > clone.log 2>&1 &
echo "clone started pid $!"
