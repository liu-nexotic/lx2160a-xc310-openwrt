# cross-build restool for aarch64 openwrt
set -e
cd /tmp
rm -rf restool
git clone --depth 1 https://github.com/nxp-qoriq/restool.git
export PATH=/home/administrator/lx2160a/openwrt/staging_dir/toolchain-aarch64_generic_gcc-14.4.0_musl/bin:/home/administrator/lx2160a/openwrt/staging_dir/host/bin:$PATH
cd restool
CC=aarch64-openwrt-linux-musl-gcc make 2>&1 | tail -3 || (meson setup build --cross-file=/dev/null 2>/dev/null; echo TRY_MESON)
ls -la restool 2>/dev/null && echo BUILT
