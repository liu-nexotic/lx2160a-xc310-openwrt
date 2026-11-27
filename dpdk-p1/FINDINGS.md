# DPDK P1/P2 结论（2026-10-21）

## 一、IOMMU 根因（已锁定并修复）

板上 DTB（ESP `/efi/openwrt/dtb/fsl-lx2160a-rdb.dtb`，ZTE 定制版）相对 NXP 上游丢了 3 处：

| 缺失/错误 | 后果 |
|---|---|
| `/soc` 无 `dma-ranges` | **致命**：`of_dma_configure_id()` 在 `force_dma=0` 时遇 `of_dma_get_range()=-ENODEV` 直接 `return 0`，**永不调用 of_iommu_configure()** → DPAA2 设备永远没有 IOMMU group |
| fsl-mc 节点无 `dma-coherent` | DMA ops 一致性判定错误（上游有） |
| `iommu-map = <0x17 0x0f 0x17 0x29>` | 只覆盖 ICID 0x17..0x3f，而 DPL 的 `icid_pool` 是 `base_icid=0, num=0x64` |

### 修复
在 DTB 中：
1. `/soc` 增 `dma-ranges = <0x0 0x0 0x0 0x0 0x10000 0x0>;`（照抄上游）
2. fsl-mc 节点增 `dma-coherent;`
3. `iommu-map` 放宽为 `<0x00 0x0f 0x00 0x1000>`
4. GRUB 启动项加 `iommu.passthrough=0`

### 结果（实测）
- IOMMU 默认域变为 `Translated`
- **新增 group 2，包含全部 99 个 DPAA2 对象**（dpni.0-3 / dpio / dpbp / dpcon / dpmcp / dpmac / dprc.1 / dprtc.0）
- dpni.0-3 的 `iommu_group` 全部指向 group 2
- eth2/eth3 仍 10G，网络正常（SSH 走 eth3 未受影响）
- 单设备 bind `vfio-fsl-mc` 成功，生成 `/dev/vfio/2`

## 二、DPDK 24.11 容器级测试

- dprc.1 unbind `fsl_mc_dprc` → bind `vfio-fsl-mc`：**成功**，eth0-3 消失（预期）
- DPDK 需环境变量 `DPRC=dprc.1`（否则 fslmc 总线静默跳过）
- fslmc 总线：`IOMMU type 1 supported`、`GROUP(dprc.1) has VFIO iommu group id = 2`、
  **成功扫描到全部 99 个对象（含 dpni.0-3）**

## 三、当前阻塞点

```
DPAA2_BUS: Unable to VFIO map (addr=0x10063a000, len=4096)
DPAA2_BUS: Unable to DMA map existing VAs: (-12 = ENOMEM)
```
- 与 `ulimit -l` 无关（已设 unlimited）
- 与内存来源无关（hugepage 与 `--no-huge` malloc 均失败，最小 4KB 也失败）
- 同时 dmesg 出现 SMMU context fault：`SID=0x17 iova=0xfffff040 fsr=0x402`（说明 SMMU 已接管 DPAA2 流量，但容器自身 DMA 目标未映射）

**判断**：主线的 `vfio-fsl-mc`（内核已标记 deprecated）与 arm-smmu 在 6.18 上的组合存在兼容问题；NXP 官方 DPAA2+DPDK 依赖其 LSDK 内核（6.12）中的 vendor 补丁。

## 四、U-Boot 评估（针对 https://github.com/lenxy-ea/lx2160a_smartnic）

- 该仓库是 **X200 板型**的完整原生启动链（RCW/PBI→TF-A→U-Boot→Linux），
  RCW/SerDes/DDR 配置（DDR3200、SerDes2 proto 5）与 XC310 不同
- 其 flash 布局为双 16MB NOR（D11/D12），含 `boot_update.py`（UART 更新）
- 我们的 XC310 是单 16MB QSPI 上的厂商 ITB（RCW+PBI+TF-A+U-Boot+MC+DPL/DPC），
  已有 d11/d12/flash-backup 全量备份与 mtdwr 工具
- **结论**：可以直接改，但风险与收益不匹配：
  1. 用 X200 的 RCW/DDR 初始化 XC310 = 大概率变砖（需外部编程器救）
  2. IOMMU 问题与 U-Boot 无关（缺的是 Linux DTB 的 dma-ranges；U-Boot 只 fixup iommu-map/msi-map）
  3. 现有 GRUB 流程下改 DTB 即可，零 flash 风险

## 五、文件
- `orig-fsl-lx2160a-rdb.dtb` / `fixed-fsl-lx2160a-rdb.dtb` / `fixed.dts`
- `p2*.sh`：带看门狗自恢复的容器级 VFIO 测试脚本
- 板上备份：`/mnt/efi/efi/openwrt/dtb/fsl-lx2160a-rdb.dtb.bak-iommu-20261021`
- 板上日志：`/root/p2.log` `/root/p2b.log` `/root/p2c.log` `/root/p2d.log` `/root/p2e.log` `/root/p2f.log`

## 六、持久化与 v5 镜像（2026-10-21 晚）

### 6.1 持久化（已在板上验证）
- `/usr/sbin/dpdk-testpmd`（30MB strip 版）
- `/usr/sbin/dpdk-mode`：`probe` / `soak <分钟>` / `restore` / `status`
- vfio 三模块留在 `/lib/modules`，用时 insmod；大页运行时按需 512×2MB（不占启动内存）
- **恢复策略修正**：`vfio → 内核驱动` 回切后网卡名/顺序会变、netifd 不重新纳桥 → br-lan 失去端口，
  所以 probe/soak 结束一律 **reboot 恢复**（已实测：probe 结束→重启→网络自动回来）

### 6.2 probe 实测（修正版，一次通过）
```
unbind dprc.1 → bind vfio-fsl-mc → probe exit=0 → restore 99 devices → reboot
Port 0..3: 30:B9:30:00:00:08/07/06/05，Port 0/1 Link up 10G，Port 2/3 down（空置）
新增 SMMU fault：2（vfio 绑定瞬间，可接受）
```

### 6.3 NAT 转发回归（通过）
- 本机 100.1.0.175 → 192.168.120.1（办公网关）：3/3 通，RTT 0.49ms
- conntrack 可见 `src=100.1.0.175 dst=... [UNREPLIED] src=... dst=192.168.120.141` → **SNAT 正常**
- 192.168.120.116 本身关机（板子直连也不通），非转发问题

### 6.4 v5 镜像（已烘好）
- 产物：`firmware-v5/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz`
  sha256 `16685839828b0be15215f4e233d2037ece350983664f1af225e6bae47f15bbbe`（28.4MB）
- rootfs：`openwrt-armsr-armv8-generic-rootfs.tar.gz` sha256 `7e421243…`
- 镜像内已验证：
  - ESP DTB = 修正版（sha `dccf6d55…`，含 `dma-ranges` + `iommu-map=<0 0x0f 0 0x1000>`）
  - rootfs 含 `lib/modules/6.18.55/{vfio,vfio_iommu_type1,vfio-fsl-mc}.ko`
  - rootfs 含 `usr/sbin/dpdk-testpmd` 与 `usr/sbin/dpdk-mode`
- 构建改动：
  - `target/linux/armsr/image/xc310-v4-dpdk.dtb`（新 DTB，v3 留档 .orig）
  - `package/kernel/linux/modules/virt.mk` 新增 `KernelPackage/vfio-fsl-mc`
  - `.config` 打开 `kmod-vfio` + `kmod-vfio-fsl-mc`
  - `files/usr/sbin/{dpdk-mode,dpdk-testpmd}`

### 6.5 passthrough 对照实验（结论：镜像不需要额外参数）
- 去掉 `iommu.passthrough=0` 后：`Default domain type: Passthrough`，但 **group 2 仍有 99 个设备**
  → 说明是否建组只取决于 DTB 的 `dma-ranges`，与 passthrough 无关
- 该模式下 `dpdk-mode probe` **exit=0**，4 口识别、Port0/1 Link up、仅绑定瞬间 2 个 SMMU fault
- 结论：**v5 镜像保持不带 `iommu.passthrough=0`** —— 路由模式走 identity 域（零翻译开销），
  DPDK 模式由 VFIO 自行接管域

### 6.6 稳定性验证（控制面）
- probe × 3（translated / passthrough 两种启动参数下）均 exit=0，自动恢复+重启正常
- soak 5 分钟：PMD 初始化、4 口配置、周期统计、干净退出；**无新 SMMU fault（仅绑定瞬间 2 个）、无崩溃**
- ⚠️ soak 的 **TX=0**：选的是 Port2/3（笼3/4 空置，无载波），DPAA2 PMD 不发包计数
  → 这轮验证的是 VFIO/DPDK 控制面稳定性，**不是数据面压测**

### 6.7 P3 数据面实测（2026-10-21 晚，已接回环线）
回环：笼3↔笼4（eth0↔eth1 / dpni.3↔dpni.2），两口 10G carrier=1。

**内核基线（两个 netns 各持一口，iperf3）**
| 场景 | 结果 |
|---|---|
| 单流 10s | **4.86 Gbps** |
| 4 流 10s | 合计 **5.84 Gbps**（2×2.9 + 2×0.02，同机收发瓶颈） |

**DPDK**
- 枚举/链路：4 口全部 `Link up at 10 Gbps FDX Fixed`
- io 自循环：每口 RX=32 / TX=32 后**停滞**（只跑了一轮）
- txonly：30s 仅 **TX=32**（一个 burst），`TX-dropped=0`
- 判断：DPAA2 PMD 的 TX 确认（tx-conf）在首批之后不再返回 → 队列满、后续 burst 阻塞；
  不是链路问题（内核同口 4.86Gbps），也不是内存/VFIO 问题（映射已成功）
- 高度怀疑 **DPDK 20.11 与 MC 10.24 的 tx-conf/DPMAC 初始化组合**不匹配
  （NXP 官方支持的是同代 LSDK 内核+DPDK 配对）

### 6.8 C1 路线实测（pagemap 内核 + PHYS_IOVA，2026-10-21 晚）
**已做**
- 内核加 `CONFIG_KERNEL_PROC_PAGE_MONITOR=y` 重编 → Image 23.36MB（关键是必须清空
  `CONFIG_INITRAMFS_SOURCE`，否则内核会内嵌 71MB rootfs 变成 84MB）
- 换内核采用双入口 GRUB（vmlinux / vmlinux.old）+ 回退标志；**踩坑**：grub.cfg 顶部的
  `if [ -f boottest ]` 会让 `set default` 失效（实测一直进旧内核），去掉后正常
- 新内核启动确认：`xck=NEW`、**`/proc/self/pagemap` 存在**
- DPDK 恢复 `RTE_LIBRTE_DPAA2_USE_PHYS_IOVA=true`

**结果**：TX 仍然只发 32 包，SMMU 仍报同一固定地址 `iova=0x06030040 SID=0x17` 写故障
（VA 模式与 PHYS 模式完全相同）→ 该地址不是 DPDK buffer，而是 **MC 固件内部 DMA 目标**，
它没有映射进容器的 IOMMU 域。

**结论**：C1 排除了 pagemap/IOVA 因素，问题收敛到 MC 内部 DMA 的域映射；
需要 NXP 厂商 DPDK（20.11-qoriq 完整树）或内核侧为容器域补 MC DRAM 映射。

### 6.9 待办
- **P3 数据面压测**：需 DAC 回环线插笼3↔笼4（eth0↔eth1）
- **NAT 吞吐**：需 LAN 侧第二台主机，或 detest 上有 root 做策略路由
- 刷写 v5：按项目惯例需拆 NGFF SSD 接 PC（`dd` 写整盘），或用后续确定的在线刷写流程

## 七、下一步选项
1. **A（推荐）**：换 NXP LSDK 6.12 内核（保留当前 DTB 修复），验证 `vfio-fsl-mc` + DPDK
2. **B**：继续在主线上调试 VFIO map ENOMEM（写最小 VFIO 测试程序定位）
3. **C**：放弃 VFIO 路线，改用 `dprc` uapi + DPDK 旧版（21.x 之前的非 VFIO 模式）

## 八、2026-10-21 深夜：动态 DPL 路线打通 IOMMU，但 TX 仍卡 32 包

### 8.1 0x06030040 的真相：它是 GIC ITS 门铃（MSI），不是 DMA buffer
- 板子 DTB：`interrupt-controller@6000000/gic-its@6020000`，`reg = <0 0x06020000 0 0x20000>`
- SMMU 故障 `iova=0x06030040` 位于 ITS 的第二个 64K 页（基址+0x10040），即 **GITS_TRANSLATER**
- 因此那是 **DPNI/DPIO 发出的 MSI 写**（内核 fsl_dpaa2_eth 卸载后残留在 MC 里的 MSI 地址），
  不是数据 buffer
- VFIO 侧无法映射它：`vfio_iommu_resv_exclude()` 会把 MSI 保留区从可映射 IOVA 里剔除，
  `VFIO_IOMMU_MAP_DMA` 对该地址一律 `EINVAL`（实测 0x06000000/0x06030000/0x80000000 全 EINVAL，
  与页大小对齐无关）

### 8.2 noiommu 路线（不可用）
- 给 vfio.ko 打开 `CONFIG_VFIO_NOIOMMU=y`（只重编 vfio.ko，vermagic 不变，可 insmod 进运行内核），
  `enable_unsafe_noiommu_mode=1` 后 DPDK 自动选 `RTE_VFIO_NOIOMMU`
- **但内核 6.18 的 `vfio_iommu_driver_allowed()` 规定：只有“本身没有 IOMMU 的组”才能用 noiommu 容器**
  （`container->noiommu == (driver == vfio_noiommu_ops)`）
- fsl-mc 设备因为我们补了 `iommu-map`，一定有 IOMMU 组 → `VFIO_SET_IOMMU(8)` 返回 ENODEV
  （"fslmc: Failed to setup VFIO iommu"，-19）
- 真要走 noiommu：必须让 fsl-mc 设备**没有 iommu-map**（改 DTB）。鉴于无人值守不能冷启动，未做

### 8.3 动态 DPL（NXP 官方做法）——IOMMU 故障消失
工具（已放板子 `/root/dpdk-tools/`，重启不丢）：
- `restool`：用 **LSDK-20.12 tag** 编译（v2.4 新版对 MC 10.24 报 "Unsupported operation"）
- `bash`：板子没有 bash，交叉静态编译 bash 5.2（musl 需 `-include unistd.h`、去掉自带 strtoimax）
- `dynamic_dpl.sh`：来自 LSDK-20.12 DPDK 树 `nxp/dpaa2/`

流程（两个 SFP 口 dpmac.3/dpmac.4）：
```sh
echo dpni.2 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind
echo dpni.3 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/unbind
restool dpni destroy dpni.2; restool dpni destroy dpni.3
export PATH=/root/dpdk-tools:$PATH DPDMAI_COUNT=2
bash /root/dpdk-tools/dynamic_dpl.sh dpmac.3 dpmac.4   # 生成 dprc.2 并自动绑 vfio-fsl-mc
DPRC=dprc.2 dpdk-testpmd -l 8-11 -m 1024 -- --portmask=0x3 --tx-first --txpkts=64
```
结果：
- dprc.2 建成（2 DPNI ↔ dpmac.3/4，34 DPIO、16 DPBP…），testpmd 正常枚举、链路 Up
- **SMMU 故障 0 个**（之前每次 8 个）→ IOMMU/门铃问题被动态 DPL 绕开了
- **但 TX 依然只发 32 包**（io 与 txonly 都是 32；RX/TX 各 32）

### 8.4 其他已排除的因素
- `dpni_set_tx_confirmation_mode(DPNI_CONF_DISABLE)`：模式确实是 AFFINE，改成 DISABLE 成功，**无改善**
- `p_des.cena_access_mode = qman_cena_direct_access`（EQCR 环 8 而非 32）：
  testpmd 卡死在 "Checking link statuses..."（100% CPU），已回退

### 8.5 当前最可能的根因（待验证）
- 32 恰好等于 **QBMAN EQCR PI 环大小**（`qbman_portal.c`: QMAN rev≥5000 + fastest access → `pi_ring_size=32`）
- 驱动 `available` 初始 32，一次满环入队后回绕成 0；靠硬件 CI 寄存器的 VB 位恢复
- 怀疑该硬件/固件组合下 PI==CI 的回绕判定失效 → 环永远“满”
- **下一步验证（成本最低）**：`--burst=16`（或 8）让环不满，若 TX 恢复即证实；
  或改用 `cena_direct_access`（环 8）+ 跳过链路等待后再测

### 8.6 ⚠️ 板子当前状态：需要人工断电重启（2026-10-21 23:20）
- 上述 `cena_direct_access` 测试使 testpmd 卡死在 "Checking link statuses"
- p11 脚本的看门狗 `reboot -f` 因 **vfio-fsl-mc 设备仍被 testpmd 占用** 而无法完成
- 之后从串口执行 `echo dpni.2 > .../vfio-fsl-mc/unbind`，内核在 `vfio_fsl_mc_remove()`
  里 **不可中断等待**（"Device is currently in use, task ash blocked until device is released"），
  串口 shell 因此卡死；板子同时失去所有 fsl-mc netdev（dprc.1 未重新枚举）
- **恢复方法：给板子断电重启（冷启动）**。MC 固件/DPL 从 ITB 重新加载，dprc.2 等运行时改动全部消失，
  网络应自动恢复
- 若冷启动后仍无网络：串口 root 登录后执行
  `echo dprc.1 > /sys/bus/fsl-mc/drivers/fsl_mc_dprc/bind`，再 `ip -br link` 确认 eth2/eth3
- 板子 rootfs 只剩约 3MB：恢复后请 `rm -rf /root/dpdk-tools/dpdk-testpmd`（15.6MB，未 strip）

### 8.7 2026-10-22 09:32 `--burst=16` 结果（重要）
- 动态 DPL + fastest 模式 + `--burst=16`：SMMU 故障 0，双口 10G link up
- 统计：t=5s 各口 RX16/TX16；t=12s 累积 RX32/TX32 → **停止点随 burst 变化（16/32）**，
  不是固定的 32
- 结论：**EQCR 环大小=32 的满环假设不成立**；现象更像“转发只进行 1~2 轮后 TX 侧不再前进”
  （可能是 lcore 侧或 TX 环在极短时间内被堵住，而非固定包数上限）
- 另外观察到一次 `mempool/dpaa2: bman release retry exceeded, low fbpr?`（缓冲区回收失败），
  下次优先排查 dpaa2 mempool/BMan 路径（可试 `--mbuf-pool-ops-name=ring_mp_mc` 对比）
- 下一步（谷时）：1) ring mempool 对比；2) 读 EQCR PI/CI 寄存器确认 MC 是否停止消费；
  3) 用 `--forward-mode=txonly` 长时间跑并观察 lcore/队列状态

### 8.8 2026-10-22 晚：找到"卡死"的真凶——错误的 testpmd 二进制 + 重启挂死原因
**两个关键教训**
1. 板子 `/root/dpdk-tools/dpdk-testpmd` 一直是 **cena_direct 版**（EQCR 环 8 / CIR 走寄存器），
   该版本在**任何内核**上都会卡在 "Checking link statuses..."，之前 5.4/5.10/6.18 的
   "换内核也卡死"很大程度是它在作祟
2. 带 vfio 绑定的状态下直接 `reboot` 会挂死（`vfio_fsl_mc_remove` 等设备释放）。
   正确做法：**先 kill testpmd → 解绑 dprc.2(vfio-fsl-mc) → destroy dprc.2 → 再 reboot**

**用正确二进制（fastest + 自旋修复、无调试打印）的实测（6.18 主线 + 动态 DPL）**
- `io` 模式双口 64B，30 秒：RX 221 / TX 221，**0 SMMU 故障、0 bman release 错误**
- 即：**数据面确实在转发，不再死锁**；但速率仅 ~7 包/秒
- 之前的"32 包停"→ 有了自旋修复后不再冻结，但吞吐仍被 **MC 对 EQCR 的消费速率**限制

**定位结论**
- 自旋修复（`qbman_swp_enqueue_multiple` 返回 0 时返回已入队部分，而不是 `loop+=0` 死循环）是必须的
- 剩余瓶颈在 MC/portal 层：EQCR 环每填满一次只被消费一轮，CI 前进极慢
- 次要问题（无害）：`mempool/dpaa2: bman release retry exceeded, low fbpr?`（BP 满时释放重试）

**下一步建议**
1. 用 `--burst=4/8` + txonly 逐秒采样，精确测 MC 的 EQCR 消费速率
2. 对比 QMAN_REV 与 `eqcr_mode`（vb_ring vs vb_array）；试 `qman_eqcr_vb_array`
3. 或直接联系 NXP：MC 10.24 + 非 NXP 内核下 DPIO portal 的 EQCR 消费异常

### 8.9 2026-10-22 22:00 MC EQCR 消费速率的进一步排查（均未解决）
实测基线：64B 与 1518B **包速率完全相同（221 包/30s ≈ 7.4 pps）**，
64B≈5.2 kbit/s、1518B≈91 kbit/s（线速含开销）；内核转发为 4.86 Gbps（慢 5 万~90 万倍）

排除项：
1. **CENA 缓存一致性**：给 EQCR FD 写入加 `dc cvac`、读 CI 前加 `dc civac` + `dsb`
   → 结果 160 包/30s（无改善）→ CENA 映射本来就是 non-cacheable，不是缓存问题
2. **lcore 的 DPIO portal**：`txonly --nb-cores=1` 仍然**只发 32 包**就停
   → 与 lcore/多核无关，是 MC 侧不再消费 EQCR
3. **TX 队列配置**：本版 MC API 的 `struct dpni_queue` 里没有 fq_size/tail-drop 字段
   （只有 destination/user_context/flc/cgid），DPDK memset(0) 不是 FQ 尺寸问题

现象收敛：**EQCR 环（16 slot × VB 双缓冲 = 32）填满后，MC 只以 ~7 次/秒消费**；
`tx_first` 的 32 包（主线程 portal）能立刻发出，之后 lcore 的 tx_burst 基本全返回 0。

下一批可试（未做）：
- `DPNI_CONF_SINGLE`（单 TX 确认队列）替代 AFFINE/DISABLE
- 在 tl;dr 层面读 MC 的 DPNI TX 统计（`dpni_get_statistics`）对比 FQ 入队/出队计数
- 用 QBMAN 的 `qbman_swp_pull`/CSCN 或读 FQ 的 "FQD"（frame queue descriptor）看 FQ 是否满
- 联系 NXP：MC 10.24 + 非 NXP 内核下 DPIO EQCR 消费异常

### 8.10 2026-10-22 23:00 又排除了三项（性能仍无提升）
- **PAUSE 流控**：testpmd `set flow_ctrl rx off tx off` 后仍是 160 包/30s → 不是反压
- **lcore portal**：`txonly --nb-cores=1` 仍只发 32 → 与多核/lcore 无关
- **DPNI_OPT_TX_FRM_RELEASE**（发送后释放缓冲到 BP）：DPNI 创建/启动失败（testpmd 无统计）
- 另：对比内核 dpio 的 portal CFG（CPBS/VPM/CPM 位）与 enqueue 描述符
  （no_orp(0) + fqid），**与 DPDK 完全一致** → 不是 portal 配置或描述符差异

### 8.11 2026-10-22 23:40 LX2160A CENA-CI 勘误修复（按用户提供的已知修复）
**背景**：LX2160A 上从 CENA 读 EQCR consumer index 会算错可用槽位（可能大于环大小），
导致重复入队/双重释放；正确做法是强制从 **CINH** 读 CI。
**证据**：我们此前的 EQCRDBG 打印里，CENA 读出的原始 CI 出现 `0x3e`(=62)、`0x8000|…`
等大于环大小(32)的值 —— 与勘误描述一致。

**改动**（`drivers/bus/fslmc/qbman/qbman_portal.c`，4 处 `_mem_back` 变体）：
```c
- s->eqcr.ci = qbman_cena_read_reg(&s->sys, QBMAN_CENA_SWP_EQCR_CI_MEMBACK) & full_mask;
+ s->eqcr.ci = qbman_cinh_read(&s->sys, QBMAN_CINH_SWP_EQCR_CI) & full_mask;
```

**实测结果**（io 64B 双口 30s）：
- 修复前：160 包；修复后：**147 包**（噪声范围内，无提升）
- `txonly` 单核：仍 32 包
- 额外试了"CI 不前进时重写 PI 门铃"：无变化
- 试 `eqcr_mode = qman_eqcr_vb_array`：testpmd 卡死（该模式在本平台不可用）

**结论**：CINH 修复是正确的（消除槽位误判/重复入队），但**不改变 MC 的服务节奏**——
与已知信息一致。MC 仍在一圈 EQCR（32 帧）后停止消费，速率 ~5-7 包/秒。
下一步只能走 MC 固件侧（NXP 支持/JTAG）或改用内核 XDP 快路径。

### 8.12 2026-10-22 23:55 其它软件侧变量（均无效）
- **stashing 关闭**（`qbman_swp_update(swp, 1)`，入队改走 CINH-direct）：仍 147 包/30s
- **DPL 资源规模**：最小(4 DPIO/4 DPBP/2 DPCON, 无 DPCI/DPDMAI) → DPL 起不来；
  中等(8/8/4/1/1) → 仍 147 包/30s
- 结论：与 portal 数量、stash、入队路径、CI 读取路径、流控、队列/T C 数、缓存维护都无关

**最终判断**：MC 固件在发完一圈 EQCR(32 帧)后只以 ~5-7 次/秒消费，是 **MC 固件侧行为**，
软件侧可调项已全部排除。已知 CINH-CI 勘误修复已合入（正确性修复，不改速率）。
后续只能：NXP MC 侧支持 / JTAG，或改用内核 XDP 快路径。

### 8.13 2026-10-22 23:57 DCA 设置排查（按已知 LX2 补丁线索）
- 我们的 TX 入队是**逐帧**设置 DCA：来自 RX 的 mbuf（有 seqn）会写
  `QBMAN_ENQUEUE_FLAG_DCA | dqrr_index` 到 EQCR 条目；描述符侧（no-ORP）DCA 位为 0
- 实验：**完全关闭逐帧 DCA**（flags[loop]=0）→ 仍 147 包/30s，**无变化**
- 结论：DCA 不是本平台的阻塞点；DCA 相关修复可保留为正确性项，但不改速率

### 8.14 2026-10-23 复盘：DPDK 瓶颈与 Chelsio 网卡无关（重要澄清）

**结论：7.4 pps 的瓶颈全部在板子的 DPAA2 DPDK PMD 侧，与发送端网卡无关。**

证据链（三条互相独立）：

1. **DPDK 测试的流量根本没经过 PC/网卡**
   §6.7 的拓扑是「板子自己的两个口用 DAC 回环线对接」（笼3↔笼4，eth0↔eth1 / dpni.3↔dpni.2）：
   - 内核基线用两个 netns + iperf3 走这条回环线；
   - DPDK 用 `io` 自循环与 `txonly`，流量由 testpmd 自己产生。
   → PC 端的 Chelsio 不在这条路径上。

2. **同一条回环线，内核能跑 4.86 Gbps**（单流 10s），4 流 5.84 Gbps。
   → 回环线、两口 10G 链路、DPAA2 硬件、内存/IOMMU 全部正常。

3. **`txonly`（完全不收包、无任何外部流量）也只发 32 包就停**。
   → 与「有没有包进来」「谁在发」无关，是 TX 确认（tx-conf）在首批之后不返回。

补充：64B 与 1518B 的包速率**完全相同**（221 包/30s），这种"与包长无关的固定低速率"
符合"TX 队列填满后停滞"的表现，而不是"外部流量没打进来"。

**反过来，Chelsio 确实污染过另一类测试**（但不是 DPDK）：
- 凡是用 PC 的 Chelsio 产生流量的内核/XDP 测试，发送侧被 cxgb4 限在 ~0.47 Gbps
  （关掉卸载后小包可到 2 Mpps、大包仍 ~0.45 Gbps），
  这些数字只能说明"板子 ≥0.47 Gbps"，不能当成板子上限。
- 2026-10-22 换成 Intel XXV710(i40e) 并重测 XDP 后，**同一个板子、同样 10G 口，
  XDP_REDIRECT 达到 9.855 Gbps（813 kpps，丢包 0.0016%）**，证明硬件完全够。

**对项目的意义**
- DPDK 路线的问题定性不变：DPDK 20.11 PMD 与 MC 10.24 的 tx-conf/队列组合不匹配（§6.7、§8.9）。
- 但**不再需要 DPDK**：XDP 快路径已能跑满 10G 线速，且多流聚合 ≥3.7 Mpps 零丢包
  （见 `XDP-测试结果.md`）。DPDK 仅保留为"若将来要用 AF_XDP/DPDK 应用"的技术债。

### 8.15 2026-10-23 10:10 P12：MC 固件与 UEFI 内存专项复测（32 包卡死复现，MC 无错误）

**目标**：按用户要求重做 DPDK 测试，重点 (1) MC 固件 (2) UEFI 内存分配是否干扰 MC；
约束：可恢复、不拆盘、不自动重启。脚本 `tools/p12-mc-mem-test.sh`，日志 `logs-2026-10-23/p12*`。

**MC 固件**
- `MC firmware version: 10.24.0`
- **`MC boot completed with status 0x3f (continuing)`** —— 正常 LX2160A RDB 为 `0x1`，
  0x3f 属异常状态位，但本次 MC 功能正常：动态 DPL 成功创建
  （34 DPIO / 16 DPBP / 8 DPCON / 2 DPNI / 2 DPC I），说明 MC 命令通道健康。
- 整个 testpmd 运行期间 **没有任何 MC 错误 / SMMU 故障 / Unhandled fault**。

**UEFI 内存**
- Linux 可见 RAM = **5.93 GiB**，分两段：
  - `0x80000000-0xf1e2cfff`（1.78 GiB）
  - `0x2080000000-0x217fffffff`（4.00 GiB）
- 文档记载物理内存 16 GB → **约 10 GB 未暴露给 Linux**。
- DT 里有 `memory@80000000`，但 `OF: reserved mem: No reserved-memory node in the DT`；
  且该节点声明为 2 GiB + 30 GiB，与实机不符（DT 为通用镜像，内核实际用 EFI 内存图）。
- 本次分配 1 GiB 大页 + DPDK 内存，MC 全程无异常 → **未发现 UEFI 内存与 MC 冲突的证据**；
  MC 自身内存很可能落在未暴露的那 ~10 GB 内（需 NXP 的 MC 内存布局才能最终确认）。

**32 包卡死（复现）**
- txonly 单口，3 秒：`TX-packets: 32  TX-dropped: 0  TX-total: 32` —— 与历史一致
  （32 = EQCR 环 16 slot × VB 双缓冲）。
- 新线索：PMD 日志
  ```
  DPAA2-PMD: dpni.2 options=0x310 conf_mode=0 (get=0)
  DPAA2-PMD: dpni.2 set conf_disable -> 0
  ```
  而上游 19.11 源码在 `tx_conf_en=0` 时应下发 **`DPNI_CONF_DISABLE`**（`dpaa2_ethdev.c:757-764`）。
  我们的 LSDK 构建实际行为与上游不符 → **TX 确认路径是首要嫌疑**：
  确认未禁用 + PMD 不回收确认队列 → 发送 FQ 填满 → EQCR CI 不再前进 → 恰好停在 32。

**现场恢复**
- dprc.2 已 destroy、vfio 三个模块已 rmmod、大页已归零；
- eth2(WAN)/eth3(LAN) 全程未动，SSH 正常；
- eth0/eth1（dpni.3/dpni.2）被测试销毁，**重启后自动恢复**（无需拆盘）。

### 8.16 2026-10-23 10:25 **结论：干扰 DPDK 的是"端口拿不到真正的链路"，不是 MC、不是内存**

**决定性实验（P13/P14，脚本 `tools/p13-ab-test.sh`、`tools/p14-linked-port-test.sh`）**

对照矩阵（同一动态 DPL）：
| 实验 | 结果 |
|---|---|
| 19.11 单队列 | TX = **32** |
| 19.11 **四队列** | TX = **128 = 4×32**（每队列恰好 32） |
| 20.11 单队列 | TX = **32** |

32 正好 = QBMAN **EQCR 环容量**（16 slot × VB 双缓冲）。也就是说：
**第一个环填满后，QBMAN 门户再也没有消费新的入队描述符** —— 即目标 **TX 帧队列(FQ)没有被排空**。

**为什么排不空：端口在 DPL 接管后没有可用链路**

1. `restool dpmac info`：
   - `dpmac.5 → dpni.1`（eth2）link is up、`dpmac.6 → dpni.0`（eth3）link is up
   - **`dpmac.3` / `dpmac.4`（动态 DPL 用的两个口）→ `No object associated`, state -1**
2. P12/P13 用 `--portmask=0x1`，实际只跑 **port0 = dpmac.3 = eth0（该笼无光模块/无载波）**；
   而 PMD 仍打印 "Link Up 10000"（PMD 的链路状态来自 DPMAC 配置，不是真实载波）→ 假 link
   → 帧发不出去 → FQ 满 → 卡在 32。
3. P14 把 **真正连着 PC 的 eth3（dpmac.6）** 交给 DPDK：
   - testpmd 的 TX 变成 **0**（PMD 看到 link down，根本没发）
   - PC 侧 `enp6s0f1np1` 的 `carrier_changes` 从 2 涨到 **6**，rx 停在 +16
   → **DPNI 交接后，DPMAC 的物理链路确实掉了，DPDK PMD 没能把它重新拉起来。**

**因此**
- MC 固件：健康（动态 DPL 创建 34 DPIO/16 DPBP 全部成功，运行期 0 错误）；`boot status 0x3f` 与 DPDK 卡死无因果。
- UEFI 内存：与 MC 无冲突证据（1 GiB 大页 + DPDK 内存分配后 MC 无任何异常）。
- **真正的干扰项：DPL/DPDK 路径下端口链路建立失败** →
  链路不通 → TX FQ 不排空 → EQCR 环满 → 恰好 32 包/队列。
- 也解释了为什么**内核/XDP 路径在同两个口上能跑满 10G**：内核的 `dpaa2-eth` 正常管理 DPMAC/PHY 链路。

**历史结论修正**：§8.9–8.13 的"MC 以 ~5-7 次/秒消费 EQCR"是被这个假象误导；
更准确的描述是"FQ 不排空导致 EQCR 环满"，根因在链路，不在 MC 的消费能力。

### 8.17 2026-10-23 **真正根因：内核缺 Lynx SerDes PHY / PCS 驱动**（x200 仓库对照）

**证据链**

1. **DTB 其实是对的**（与 x200 完全同构）：
   - `/soc/fsl-mc@80c000000/dpmacs/dpmac@3`: `phy-mode=10gbase-r`、`managed=in-band-status`、`phys=<&serdes>`
   - `dpmac@4` 同样；`/soc/phy@1ea0000`（Lynx 28G SerDes PHY，8 lane）`status=okay`
   - `mdio@8c0f000/8c13000/8c17000/8c1b000`（PCS MDIO）节点齐全
2. **内核启动直接报错**：
   ```
   Failed to create device link (0x180) with supplier 1ea0000.phy for dpmac@6 / @5 / @4 / @3
   ```
   四个 DPMAC 全部**无法绑定 SerDes PHY** —— 供应者不存在。
3. **驱动确实没编进去**：
   - `/lib/modules/$(uname -r)/kernel/drivers/net/pcs/` → **不存在**
   - `/lib/modules/.../drivers/phy/freescale/` → 空
   - `lsmod` 只有无关的 `pcs_xpcs`（stmmac 用）
4. 结果：DPMAC 退化为 **`DPMAC_LINK_TYPE_FIXED`**（实测四口都是），没有 in-band 链路管理；
   DPNI 交给 DPDK 后链路立刻掉 → TX FQ 排不空 → EQCR 环满 → **每队列 32 包卡死**。

**x200 为什么没这个问题**
- 它的 DTS 同样写 `phys=<&serdes_1 N>` + `phy-mode` + `managed="in-band-status"`，
  但 BSP 内核**编了** `CONFIG_PHY_FSL_LYNX_28G` 与 `CONFIG_PCS_LYNX`，
  并把 PCS MDIO 时钟设为 **2.5 MHz**（`pcs_mdio3..6 { clock-frequency = <2500000>; }`）。
- 它的 `x200_manual_rate.c` 通过运行时改 `phy-mode`（10gbase-r / 25gbase-r）来切换端口速率，
  说明**端口速率是由 SerDes PHY/PCS + phy-mode 决定的，与 U-Boot 无关**。

**结论**
- 换 U-Boot 解决不了：链路问题的根因在**内核驱动缺失**，且发生在 Linux 运行时。
- 正确修法：重编内核，打开
  - `CONFIG_PHY_FSL_LYNX_28G`（drivers/phy/freescale/phy-fsl-lynx-28g.c）
  - `CONFIG_PCS_LYNX`（drivers/net/pcs/pcs-lynx.c）
  - 可选 `CONFIG_SFP`；PCS MDIO 时钟按 x200 设 2.5 MHz
- DPSW：x200 的 DPL 里**也没有** dpsw（只有 4 dpni/4 dpmac/10 dpio/40 dpcon/35 dpmcp/4 dpbp），
  与我们的板子完全一致 → DPSW 不是差异点，需要的话只能改 DPL。

### 8.18 2026-10-23 **内存"16GB vs 8GB"问题核实（串口启动日志）**

**方法**：PC 串口（CH340 /dev/ttyUSB0, 115200）抓完整启动日志。

**结论一：当前固件没有把内存错认成 16 GB**
```
NOTICE:  UDIMM M471A1K43DB1-CTD          ← Samsung 8GB 1Rx8 (新换的模块)
ERROR:   cal_ddr_addr_dec ba_intlv 0x0   ← DDR 地址解码报错
NOTICE:  DDR4 UDIMM with 1-rank 64-bit bus (x8)
NOTICE:  8 GB DDR4, 64-bit, CL=13, ECC off
```
固件由 SPD 正确识别出 **8 GB / 1 rank / x8 / CL13**，没有 16 GB 误报。

**结论二：真正的问题是约 2 GiB 没被映射**
内核早期内存范围 = 低窗 `0x80000000-0xfbdf ffff`（≈1.94 GiB）+ 高窗 `0x2080000000-0x217fffffff`（4 GiB）
= **5.94 GiB**。8 GiB 模块本应是「低窗 2 GiB + 高窗 6 GiB」，高窗少 2 GiB。
对应 BL2 的 `cal_ddr_addr_dec ba_intlv 0x0` 错误（bank 地址解码失败）。

**同类案例**：SolidRun LX2160ACEX7 的 BL2 日志出现**完全相同的错误**，
那台板子把 8 GB 模块报成了 **16 GB**（`KHX3200C20S4/8G` → "16 GB DDR4"、U-Boot "DRAM: 15.9 GiB"）。
说明 `cal_ddr_addr_dec` 是 **BL2/ATF 对 1-rank x8 DIMM 的已知缺陷**，
不同 RCW/版本下表现为「报错尺寸偏大(16G)」或「映射缺 2G」。

**影响与建议**
- 与 DPDK 端口卡死**无关**（那是缺 Lynx PHY/PCS 驱动，见 §8.17）。
- 5.94 GiB 对路由/XDP/DPDK 大页都够用；生产可用。
- 若要恢复完整 8 GiB：需要**升级 ATF/BL2**（属于引导固件，需写 QSPI，风险高），
  或改用支持该 DIMM 的 RCW/DDR 参数。**不建议在可恢复性未落实前动**。
