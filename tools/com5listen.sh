#!/bin/bash
# COM5 (CH340 @ ttyUSB0) boot logger
stty -F /dev/ttyUSB0 115200 raw -echo -echoe -echok -ixon
exec cat /dev/ttyUSB0 >> /mnt/c/Users/Administrator/Desktop/LX2160A/work/boot-v3-20261009.log
