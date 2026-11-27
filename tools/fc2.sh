#!/bin/sh
F=/proc/device-tree/soc/flexspi@20c0000
ls $F
echo ==compatible==
cat $F/compatible | tr "\0" " "; echo
echo ==reg==
hexdump -C $F/reg | head -2
echo ==children==
find $F -mindepth 1 -maxdepth 1 -type d
