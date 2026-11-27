#!/bin/bash
# bidirectional serial bridge: stdin -> ttyUSB0, ttyUSB0 -> stdout (raw)
exec 3<>/dev/ttyUSB0
stty -F /dev/ttyUSB0 115200 raw -echo -echoe -echok -ixon
coproc CAT { cat <&3; }
cat | cat >&3
