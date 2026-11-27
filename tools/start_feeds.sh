#!/bin/bash
cd ~/lx2160a/openwrt
export SOURCE_DIR_PROG_CHECK=0
setsid nohup bash -c "export http_proxy=http://10.1.0.36:2092 https_proxy=http://10.1.0.36:2092 no_proxy=localhost,127.0.0.1,.openwrt.org,openwrt.org,.kernel.org; ./scripts/feeds update -a > ../feeds_update.log 2>&1 && ./scripts/feeds install -a >> ../feeds_update.log 2>&1; echo FEEDS_DONE_RC=\$? >> ../feeds_update.log" > /dev/null 2>&1 < /dev/null &
echo feeds started
echo "=== armsr config-6.18 relevant symbols ==="
grep -nE 'FSL_MC|DPAA2|DSA|SWITCHDEV|PHYLINK|LYNX|PPPoE|PPPOE|CLS_FLOWER|FLOW_TABLE|OPENVSWITCH|PCSLYNX|PCS' target/linux/armsr/config-6.18 | head -40
echo "=== phy Kconfig names ==="
grep -nE 'config ' drivers/phy/freescale/Kconfig | tail -8
grep -nE 'config ' drivers/net/pcs/Kconfig
