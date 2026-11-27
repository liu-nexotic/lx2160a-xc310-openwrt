#!/bin/sh
echo "==MTD=="
cat /proc/mtd 2>/dev/null || echo none
ls /dev/mtd* 2>/dev/null
echo "==SPI=="
ls /sys/class/spi_master 2>/dev/null || echo no-spi-master
echo "==DT-nodes=="
ls /proc/device-tree/soc/ | grep -iE "spi|qspi|flex" || echo no-spi-in-dt
echo "==modules=="
zcat /proc/config.gz 2>/dev/null | grep -E "FLEXSPI|MTD_SPI|SPI_NOR" || grep -rE "FLEXSPI" /boot/config* 2>/dev/null || echo no-config-access
echo SPICHECK_DONE
