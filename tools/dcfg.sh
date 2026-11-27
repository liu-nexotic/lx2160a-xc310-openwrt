#!/bin/sh
cat /proc/device-tree/soc/dcfg@1e00000/compatible | tr "\0" " "
echo
ls /proc/device-tree/soc/dcfg@1e00000/
