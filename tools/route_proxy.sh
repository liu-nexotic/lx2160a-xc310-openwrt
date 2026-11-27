#!/bin/bash
cd ~/lx2160a/openwrt
echo "files: $(ls | wc -l)"; ls | head -25
# proxy routing: global on, direct for fast mirrors
NP=".openwrt.org,openwrt.org,.kernel.org,.gnu.org,.ngn.eu,.apache.org,.openssl.org,.sourceforge.net,zlib.net,.curl.se,.python.org,.nongnu.org,.savannah.nongnu.org,.isc.org,.freedesktop.org"
sed -i "s/^export no_proxy=.*/export no_proxy=localhost,127.0.0.1,::1,$NP/" ~/.bashrc
sed -i "s/^proxy=.*/proxy = http:\/\/10.1.0.36:2092/" ~/.curlrc 2>/dev/null || true
echo 'noproxy = .openwrt.org,openwrt.org,.kernel.org,.gnu.org,.apache.org,.openssl.org' >> ~/.curlrc
grep -n "no_proxy" ~/.bashrc | head -2
cat feeds.conf.default
