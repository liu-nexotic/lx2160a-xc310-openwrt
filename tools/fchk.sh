#!/bin/sh
echo "==flexspi status=="
cat /proc/device-tree/soc/flexspi@20c0000/status 2>/dev/null | tr -d "\0"; echo
echo "==dspi statuses=="
ls -d /proc/device-tree/soc/dspi* | head -3
echo "==kernel flexspi=="
find /lib/modules -iname "*flexspi*" 2>/dev/null || echo no-module-file
echo "==spi-nor mtd=="
find /lib/modules -iname "*mtd*" -o -iname "*spi-nor*" 2>/dev/null | head -5
echo DONE2
