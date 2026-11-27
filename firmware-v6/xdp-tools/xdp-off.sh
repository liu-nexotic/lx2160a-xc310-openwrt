#!/bin/sh
if [ -f /usr/bin/xdprelay ]; then
    /usr/bin/xdprelay eth3 eth2 detach && echo "XDP 已卸载"
else
    echo "缺少 /usr/bin/xdprelay"
fi
