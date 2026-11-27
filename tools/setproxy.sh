#!/bin/bash
cd ~/lx2160a
if [ -d openwrt/.git ]; then git -C openwrt log --oneline -1 2>/dev/null || echo "clone still running: $(du -sh openwrt 2>/dev/null)"; else echo "no repo"; tail -3 clone.log; fi
# proxy config for WSL
P=http://10.1.0.36:2092
grep -q "10.1.0.36:2092" ~/.bashrc 2>/dev/null || cat >> ~/.bashrc <<EOF
export http_proxy=$P https_proxy=$P all_proxy=$P
export HTTP_PROXY=$P HTTPS_PROXY=$P ALL_PROXY=$P
export no_proxy=localhost,127.0.0.1 ::1
EOF
echo "proxy=10.1.0.36:2092" > ~/.curlrc
grep -q proxy ~/.wgetrc 2>/dev/null || printf 'proxy = http://10.1.0.36:2092\n' > ~/.wgetrc
git config --global http.proxy $P; git config --global https.proxy $P
timeout 20 git ls-remote https://github.com/jerrykuku/luci-theme-argon HEAD | head -1
