#!/bin/sh
dmesg | grep -aiE "fspi|flexspi|qspi|spi-nor|m25p|spi_master" | head -10
echo ===PROBE===
ls /sys/bus/spi/devices/ 2>/dev/null; ls /sys/class/spi_master/ 2>/dev/null
