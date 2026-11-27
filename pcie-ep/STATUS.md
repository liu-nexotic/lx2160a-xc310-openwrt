# PCIe EP 联机测试状态（2026-10-23）

## 已达成
- x8 口 = PCIE5 @ 0x3800000（SerDes3 协议 0x02，8 lane）
- RCW `HOST_AGT_PEX5` = 1 → **硬件本来就是 EP 模式**
- 板端内核已加 EP 支持：`CONFIG_PCI_ENDPOINT(_CONFIGFS) / PCI_EPF_TEST / PCI_LAYERSCAPE_EP / PCIE_DW_EP`
- 设备树叠加层新增 `pcie_ep@3800000` + 256MB 预留窗口(0x2100000000)
- GRUB 新增 `OpenWrt (PCIe EP)` 条目（默认项，vmlinux-ep + fsl-lx2160a-rdb-ep.dtb）
- 主机侧枚举成功：`01:00.0 [1957:2160]`，链路 `8GT/s x8`（重训后可能降到 2.5GT/s x8）

## 关键结论
1. EP 配置空间里 SR-IOV 能力是 DWC 默认垃圾值（64 VF），会让主机预留下大量 VF BAR 空间
   → 用 `/usr/bin/epcfg fix` 从能力链里摘除，并把假 PF1 标记成 ffff:ffff
2. 主机内核对**热添加**的设备不做 BAR 资源分配（PCIe 根端口资源已固化，未触发 `pci=realloc`）
3. 解决办法：在 EP 的 BAR 寄存器里**预写**落在桥窗口内的合法地址，主机扫描时会采纳
   （`/sys/bus/pci/devices/0000:01:00.0/resource` 已显示地址）
4. 但主机仍未 `claim` 这些资源 → `enable` 失败、mmap 报 EPERM
5. 主机开了 Secure Boot → kernel lockdown=integrity → `/dev/mem`、`setpci`、动态调试全部被禁

## 下一步选项
A. 让 BIOS 枚举到活的 EP：**板子先重启（EP 重新初始化）→ 马上重启 PC**，BIOS 就能分配并 claim BAR
   （第一次装机时就是这样，BAR 有地址；但那次 EP 配置还没生效，读到的是默认 ID）
B. 关掉 PC 的 Secure Boot → lockdown 解除 → 可用 /dev/mem + setpci 直接操作 BAR，最省事
C. 板端内核改动：让 EP 在 link-up 时重新初始化配置空间（现在只在 probe 时初始化一次）

## 工具
- 板端 `/usr/bin/epcfg`：`dump | fix | pref | addr <b0> <b4> | cls <v> | bar <a> | mem <a> <n>`
  （源码在 PC: /mnt/123/F/个人备份/LX2160A/pcie-ep/epcfg.c）
- 板端 `/usr/local/sbin/pcie_ep_setup.sh`：configfs 绑定 pci_epf_test（VID:DID 1957:2160）
- `/etc/rc.local` 已加入上述两个脚本，开机自动生效

## ★ 2026-10-23 21:5x 突破：数据通路打通（双向）

### 根因（最后一个卡点）
PC 侧根端口 `00:01.0` 的**内存窗口寄存器是坏的**：
- 原值：mem base=`0xFFF0`, limit=`0x0000` → 窗口关闭 → 任何内存事务都不过桥（但配置空间正常）
- 修好后：base=`0x8100`, limit=`0x827F` → 窗口 = `0x81000000-0x827FFFFF`

### 工作原理（已验证）
板端（EP）：
```
/usr/bin/epcfg bar  0x81200000          # BAR0 = 0x81200000, 开 Memory+BusMaster
/usr/bin/epcfg atuin 0x81200000 0x2100000000 256 0   # 入站 ATU: PCI 0x81200000 -> DRAM 0x2100000000
```
主机（RC）：
```
setpci -s 00:01.0 20.w=8100    # 桥窗口 base
setpci -s 00:01.0 22.w=827f    # 桥窗口 limit
setpci -s 00:01.0 04.w=0006    # 桥 Memory+Master
setpci -s 01:00.0 10.l=81200000  # EP BAR0
setpci -s 01:00.0 04.w=0006      # EP Memory+Master
```
验证：
- 主机写 BAR0 → 板子 `0x2100000000` 读到 `deadbeefcafebabe1122334455667788` ✅
- 板子写 `0x2100000000` → 主机读 BAR0 得到 `cafed00d0011223344...` ✅

### 性能（粗测，128KB BAR4 路径）
- 写 ≈ 13 MB/s，读 ≈ 0.7 MB/s（Python mmap + UC 映射 + 链路仅 2.5GT/s）
- 待优化：链路升速（EP 报 "2.5GT/s downgraded"，8GT/s 训练未成功）、驱动/WC 映射、更大 BAR

### 备注
- 板端 `epcfg bar4` 模式未编译进去（源码替换失败），需重新加
- 板端 BAR/ATU 设置在板子重启后丢失；主机桥窗口在 PC 重启后恢复成坏值
- 因此完整复现需要跑上面两组命令

## ★ 链路升速到 8GT/s × 8（2026-10-23 22:0x）

原因：根端口 `LNKCTL2`（PCIe cap + 0x30 = 0x70）的目标速率只有 1（2.5GT/s）。
修复：
```
setpci -s 00:01.0 70.w=0003        # 目标速率 3 = 8GT/s
setpci -s 00:01.0 50.w=<old|0x20>  # LNKCTL bit5 = retrain
```
结果：两端都变成 `Speed 8GT/s, Width x8` ✅

**注意**：链路重训会触发 EP 热复位（BAR 清零、cmd=0、ATU 复位），
所以重训后必须**重新执行板端 BAR/ATU + 主机 BAR 配置**。

8GT/s 下双向复测通过：
- 主机写 `1122334455667788...` → 板子 0x2100000000 读到 ✅
- 板子写 `f00dbabe12345678...` → 主机读 BAR0 得到 ✅

### 性能说明
Python + /dev/mem 是 UC（非缓存）访问，每 8 字节一次总线事务：
- 写 ≈ 13 MB/s，读 ≈ 1.2 MB/s
这是 **CPU 侧开销**，不是链路瓶颈；要跑真实带宽需要驱动 + WC 映射（或 DMA）。

## ★ 带宽实测（2026-10-23 22:2x，链路 8GT/s × 8）

用户态 /dev/mem MMIO（BAR0 256B 窗口，UC 映射）：

| 访问 | 带宽 | 每事务 |
|---|---|---|
| 写 256B 块 | **380 MB/s** | 673 ns |
| 写 32B | 153 MB/s | 209 ns |
| 写 4B | 19 MB/s | 207 ns |
| 读 256B 块 | **32 MB/s** | 7989 ns |

结论：
- 单次 MMIO 事务固定开销 ≈ **200 ns**（写）/ ≈ 250 ns per 8B（读，非 posted 串行）
- **链路不是瓶颈**（8GT/s × 8 ≈ 7.8 GB/s），瓶颈是用户态 MMIO 的逐事务开销
- 要跑出真实带宽需要：
  1. 内核驱动 + `ioremap_wc()`，连续大块 memcpy → 写方向预计 2-4 GB/s
  2. 扩大 EP 的 BAR（当前 BAR0=256B、BAR4=128K）→ 改板端 ep driver 的 epf BAR 大小
  3. 读方向最好用 DMA（EP 出站 ATU 写主机内存，或主机 DMA 引擎）

### 已知遗留问题
- BAR4（128K，0x81400000 → 0x2100000000）ATU 已配置但主机写入未落到 DRAM，原因待查
- 链路重训会复位 EP 配置，重训后必须重新配置 BAR/ATU

## ★ 用 PCIe 通路从外部实测板卡内存映射（2026-10-23 23:0x）

方法：EP 入站 ATU 把任意板子物理地址映射到 BAR0，PC 侧直接读写。

### 实测结果（写-读回判据）
| 板子物理范围 | 大小 | 结论 |
|---|---|---|
| 0x8000_0000 - 0xFFFF_FFFF | 2 GB | ✅ 已解码 |
| 0x2080_0000_00 - 0x217F_FFFF_FF | 4 GB | ✅ 已解码 |
| 0x2180_0000_00 及以上 | — | ❌ 未解码（写入不落地） |
| 0x1_0000_0000 / 0x10_0000_0000 | — | ❌ 未解码 |

**总计解码 6 GB，DIMM 是 8 GB → 确实缺 2 GB，是 BL2 解码问题，不是设备树问题。**

### 附带结论
- 设备树 /memory 高端写成 30GiB（0x7_80000000）是错的，内核实际只用到解码范围（~6.2GB）。
  已做一份 `fsl-lx2160a-rdb-ep8g.dtb`（改成 6GiB）并加了 GRUB 条目，
  但因为解码本身只有 6GB，**MemTotal 不变**（5.74GB）。
- 内核日志：`Memory: 5671660K/6223872K available`，印证总可用 ~6.2GB。

### 这个能力本身很有用
- 现在是"外部内存调试器"：PC 可以读写板卡任意物理地址（只要 ATU 能映射）
- 可以用来：验证 DDR 解码窗口、读写未映射区域做硬件诊断、直接访问板卡外设寄存器
- 注意：写板卡**在用**的内存会破坏系统，只在空闲/未映射区做写测试

## ★ 第1步：DDR 解码寄存器调查（2026-10-23 23:3x）

- 设备树里 DDR 控制器：`memory-controller@1080000`（ddr1）/ `@1090000`（ddr2），
  与 U-Boot 的 `CFG_SYS_FSL_DDR_ADDR = IMMR+0x80000` 一致 → 基址确认是 0x1080000。
- 但板子 Linux 读 0x1080000 整个 4KB：**几乎全 0**（只有 0x0 = 0xff010000）。
  对照：读 GIC 0x6000000 正常（0x12=GICD_CTLR）→ 工具本身没问题。
- 结论：DDR 控制器寄存器是 **安全世界专属**（ATF/CSU 保护），
  非安全的 Linux 读不到，所以从 Linux 侧**无法读取也无法修改 DEC 寄存器**。

### 因此：
- 第2步（运行时改 DEC 补出 2GB）也被同一限制堵死。
- 只能回到第3步：修 BL2（在安全世界启动早期配置 DEC）。

### 但第1步的目标（确认解码范围）已经由 PCIe 外部实测达成：
写在 STATUS 上半部分 —— 解码 = 2GB(0x80000000) + 4GB(0x2080000000) = 6GB，DIMM 8GB。
