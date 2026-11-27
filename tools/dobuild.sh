#!/bin/bash
cd ~/lx2160a/openwrt
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export http_proxy=http://10.1.0.36:2092 https_proxy=http://10.1.0.36:2092
export no_proxy=localhost,127.0.0.1,.openwrt.org,openwrt.org,.kernel.org,cdn.kernel.org,.gnu.org
make -j40 -l40 > ~/lx2160a/build.log 2>&1
echo BUILD_RC=$? >> ~/lx2160a/build.log
