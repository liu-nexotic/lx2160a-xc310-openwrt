#!/bin/bash
P=http://10.1.0.36:2092
echo "--- proxy direct reachability from WSL ---"
timeout 8 curl -sI -x $P http://nope.invalid -o /dev/null -w "curl-proxy-bogus: %{http_code}\n"
echo "--- github via proxy ---"
timeout 15 curl -sI -x $P https://github.com -o /dev/null -w "github: %{http_code} time=%{time_total}s\n"
timeout 15 curl -sI -x $P https://raw.githubusercontent.com/torvalds/linux/master/README -o /dev/null -w "raw-gh: %{http_code} time=%{time_total}s\n"
echo "--- openwrt.org direct (no proxy) ---"
timeout 15 curl -sI --noproxy '*' https://git.openwrt.org/openwrt/openwrt.git/info/refs?service=git-upload-pack -o /dev/null -w "openwrt-direct: %{http_code}\n"
timeout 15 curl -sI --noproxy '*' https://cdn.kernel.org/pub/linux/kernel/v6.x/ -o /dev/null -w "kernel-cdn-direct: %{http_code}\n"
echo "--- openwrt.org via proxy (fallback) ---"
timeout 15 curl -sI -x $P https://cdn.kernel.org/pub/linux/kernel/v6.x/ -o /dev/null -w "kernel-cdn-proxy: %{http_code}\n"
echo "--- clone progress ---"
du -sh ~/lx2160a/openwrt 2>/dev/null; git -C ~/lx2160a/openwrt log --oneline -1 2>/dev/null || echo CLONING
