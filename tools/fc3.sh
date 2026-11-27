#!/bin/sh
M=/proc/device-tree/soc/flexspi@20c0000/marconix@0
ls $M
echo ==compatible==
cat $M/compatible | tr "\0" " "; echo
echo ==jedec==
hexdump -C $M/* 2>/dev/null | head -6
echo ==parts==
find $M -mindepth 1 -maxdepth 1
