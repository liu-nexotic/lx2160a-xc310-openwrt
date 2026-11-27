#!/bin/sh
dmesg | grep -ai fspi
dmesg | grep -ai spi-nor
dmesg | grep -a "No syscon"
echo PROBE_END
