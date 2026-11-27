#!/bin/sh
cat > /etc/apk/repositories.d/customfeeds.list <<EOF
http://192.168.120.104:8080/aarch64_generic/base/packages.adb
http://192.168.120.104:8080/aarch64_generic/packages/packages.adb
http://192.168.120.104:8080/aarch64_generic/luci/packages.adb
http://192.168.120.104:8080/aarch64_generic/routing/packages.adb
http://192.168.120.104:8080/aarch64_generic/telephony/packages.adb
http://192.168.120.104:8080/aarch64_generic/video/packages.adb
EOF
cat /etc/apk/repositories.d/customfeeds.list
apk update 2>&1 | tail -8
