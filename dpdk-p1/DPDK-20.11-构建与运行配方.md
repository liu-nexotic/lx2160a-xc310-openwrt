# DPDK 20.11.10 交叉编译配方（aarch64 musl，LX2160A）

## 为什么是 20.11 而不是 24.11
板上 MC 固件 = **10.24.0**，DPDK 的 fslmc 总线门限：
- 24.11 要求 MC ≥ 10.37 → 报 `MC version not compatible`
- 放宽门限后仍失败：`dpni_get_attributes` 返回 -95(EOPNOTSUPP)，MC 命令集不兼容
- **20.11 / 21.05 / 21.08 要求 MC ≥ 10.18** ✅

## 源码
```
https://mirrors.aliyun.com/debian/pool/main/d/dpdk/dpdk_20.11.10.orig.tar.xz
（官方 fast.dpdk.org 在国内不稳定，阿里云 Debian 源最快）
```

## 工具链
OpenWrt staging 工具链 aarch64-openwrt-linux-musl-gcc 14.4.0（与板子镜像同源 r0-76144d6）

## 必需补丁（3 处）
1. **musl 无 `pread64/pwrite64`**
   `drivers/bus/pci/linux/pci_vfio.c`: `pread64→pread`、`pwrite64→pwrite`
2. **musl 无 `execinfo.h`**
   在工具链 include 放 no-op 桩：
   `staging_dir/toolchain-aarch64_generic_gcc-14.4.0_musl/include/execinfo.h`
3. **内核未开 CONFIG_PROC_PAGE_MONITOR（无 /proc/self/pagemap）**
   运行时显式 `--iova-mode=va`（20.11 的 fslmc 在 VA 模式下不做 virt2phy，无需改代码）

> 24.11 若仍要用：还需给 `fslmc_map_dma()` 打 VA 模式跳过 virt2phy 的补丁 + 放宽 MC 版本门限，
> 但 MC 10.24 的命令集不支持，故不推荐。

## 构建命令
```bash
cd dpdk-stable-20.11.10
export PATH=<toolchain>/bin:$PATH STAGING_DIR=<openwrt>/staging_dir
export PKG_CONFIG_PATH=<openwrt>/staging_dir/target-aarch64_generic_musl/usr/lib/pkgconfig
export PKG_CONFIG_SYSROOT_DIR=<openwrt>/staging_dir/target-aarch64_generic_musl

meson setup build --cross-file ../cross-a64.txt \
  -Dbuildtype=plain -Ddefault_library=static -Dmachine=generic \
  -Dtests=false -Dexamples= -Denable_kmods=false -Denable_docs=false -Dwerror=false \
  -Ddisable_drivers=bus/dpaa,event/dpaa,mempool/dpaa,net/dpaa,crypto/dpaa,crypto/caam_jr,compress/qat,compress/isal,compress/zlib,compress/ocf,regex/*,bus/ifpga,net/axgbe

ninja -C build app/dpdk-testpmd
```

cross file（`cross-a64.txt`）：
```ini
[binaries]
c = '<toolchain>/bin/aarch64-openwrt-linux-musl-gcc'
ar = '<toolchain>/bin/aarch64-openwrt-linux-musl-ar'
strip = '<toolchain>/bin/aarch64-openwrt-linux-musl-strip'
pkgconfig = '<openwrt>/staging_dir/host/bin/pkg-config'
python = ['/tmp/opencode/venv2/bin/python']
[properties]
needs_exe_wrapper = true
[host_machine]
system = 'linux'
cpu_family = 'aarch64'
cpu = 'generic'
endian = 'little'
```

## 板端运行
```sh
insmod /lib/modules/6.18.55/vfio.ko
insmod /lib/modules/6.18.55/vfio_iommu_type1.ko
insmod /lib/modules/6.18.55/vfio-fsl-mc.ko
echo 512 > /sys/kernel/mm/hugepages/hugepages-2048kB/nr_hugepages
mount -t hugetlbfs nodev /dev/hugepages

# 容器交给 VFIO（eth0-3 会消失，SSH 断）
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/unbind
echo vfio-fsl-mc > /sys/bus/fsl-mc/devices/dprc.1/driver_override
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/bind

export DPRC=dprc.1
/tmp/dpdk-testpmd -l 8-11 -m 1024 --iova-mode=va -- --total-num-mbufs=8192 -i

# 恢复
echo dprc.1 > /sys/bus/fsl-mc/drivers/vfio-fsl-mc/unbind
echo "" > /sys/bus/fsl-mc/devices/dprc.1/driver_override
echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/bind
```

## 实测结果（2026-10-21）
- dpni.0-3 全部创建，Port 0/1 Link up 10 Gbps，Port 2/3 down（eth1/eth0 空置）
- MAC 与内核口一一对应（30:B9:30:00:00:08/07/06/05）
- testpmd 正常退出 rc=0

## 注意
- `/tmp` 为 tmpfs，重启即丢 → 二进制要先重新推送
- 运行期必须 `ulimit -l unlimited`（大页锁内存）
- 容器绑定期间 eth0-3 全部消失，务必用带看门狗的脚本（见 p2-container-test.sh）
