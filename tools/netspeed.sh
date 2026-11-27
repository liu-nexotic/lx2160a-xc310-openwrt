#!/bin/bash
P=http://10.1.0.36:2092
cd /tmp
echo "--- speed test: kernel.org tarball, direct vs proxy (8s each) ---"
timeout 8 curl -s -o d.bin --noproxy '*' https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.12.tar.xz -w "direct: %{speed_download} B/s size=%{size_download}\n"
rm -f d.bin
timeout 8 curl -s -o p.bin -x $P https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.12.tar.xz -w "proxy:  %{speed_download} B/s size=%{size_download}\n"
rm -f p.bin
echo "--- github dl via proxy speed ---"
timeout 8 curl -s -o g.bin -x $P -L https://github.com/openvswitch/ovs/archive/refs/tags/v3.4.2.tar.gz -w "github-proxy: %{speed_download} B/s size=%{size_download}\n"
rm -f g.bin
echo "--- clone state ---"
git -C ~/lx2160a/openwrt log --oneline -1; du -sh ~/lx2160a/openwrt
