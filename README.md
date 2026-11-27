# ZTE Neo XC310 (NXP LX2160A) OpenWrt 再开发项目总览

> **最后整理日期**：2026-11-27（最新实验与生产定案记录至 **2026-10-24**）  
> **项目性质**：自有硬件非营利个人研究与再开发（OpenWrt / Linux 6.18 / DPAA2 / XDP / PCIe EP / 固件逆向）

---

## 一、硬件画像与物理约束

| 模块 | 规格与实测事实 | 关键注意事项 |
|---|---|---|
| **SoC** | NXP Layerscape **LX2160A** rev 2.0（本板启用 **16× Cortex-A72 @ 2.0 GHz**） | SMP 16 核并行效率 91.6%；A72 无 ARMv8 Crypto 指令集，硬件加密走片上 **CAAM** |
| **内存** | 单条 8 GB DDR4 UDIMM（`M471A1K43DB1-CTD`, 1Rx8） | **硬约束：单条内存必须插在 DIMM 插槽 1**（插槽 2 训练失败不开机）；因厂商 BL2 解码缺陷仅映射 **6 GB**（OS 可见 ~5.74 GB） |
| **启动固件** | 双片 16 MiB QSPI NOR（`W25Q128.V` 3.3V）+ EPLD 看门狗 | `RCW → TF-A(BL2/BL31) → EDK2 UEFI + MC FW v10.24.0 → GRUB`；启动未喂狗约 2.5 分钟自动切副片复位；**主/副当前均为原厂 BL2** |
| **存储** | 板载 32 GB M.2 2242 SATA SSD（`TS32GMTS400I`） | 存放 EFI 分区（GRUB + 内核 + 64KB 填充版 DTB）与 OpenWrt Ext4 根文件系统 |
| **网络端口** | 4× SFP+ 笼位（`mac@3/4/5/6` → `eth0~eth3`），1G RJ45 已物理拆除 | RCW `SRDS_PRTCL_S1=0x16` 锁定物理通道为 **纯 10G XFI**（不支持 25G，也不向下兼容 1G/2.5G/5G）；SFP 笼 I2C 未连 SoC，OS 无法读光模块 EEPROM |
| **PCIe 金手指** | PCIE5 @ `0x3800000`（SerDes3 协议 `0x02`，x8） | RCW `HOST_AGT_PEX5=1` 硬件固定为 **Endpoint (EP)** 模式；已验证 Gen3 `8GT/s × 8` 双向通信，日常**脱机独立供电运行，不插主机槽** |
| **调试串口** | PL011 `ttyAMA0` @ `0x21c0000`（`115200 8N1`，CH340） | UEFI/GRUB 阶段严禁向串口灌入字符，否则会打断自动引导 |

---

## 二、当前运行状态与生产配置（截至 2026-10-24）

### 1. 运行形态定案
- **脱机独立运行（Standalone）**：独立电源供电，板载 SSD 引导 OpenWrt（内核 `6.18.55`），不依赖 PC 主机 PCIe 插槽。
- **长期推荐引导项**：GRUB 默认建议设为常规内核项 `OpenWrt (v5.1 pagemap)`（`vmlinux` + `fsl-lx2160a-rdb.dtb`；实验室 PCIe EP 阶段曾切至第 6 项 `OpenWrt (PCIe EP, 8GB)`）。

### 2. 生产双 WAN 故障转移拓扑（2026-10-24 上线）
| 接口 | 角色 | 协议 / 地址 | 说明 |
|---|---|---|---|
| `eth1` | **LAN / 管理口** | 静态 `192.168.120.1/24` | Web (LuCI Argon 中文) 与 SSH 管理入口 |
| `eth2` (`pppoe-wan`) | **主 WAN** | PPPoE（`metric 10`） | 运营商万兆光猫桥接，账号大写，默认主出口 |
| `eth3` (`swan`) | **备 WAN** | DHCP `192.168.110.8/24`（`metric 20`） | 上游 `192.168.110.1`；同时承载 `10.25.0.0/24` 固定静态路由 |

- **三层无缝切换**：路由 metric 秒级兜底 + `/usr/bin/wan-failover.sh`（procd 守护，5s×3 探测 `223.5.5.5`，故障提 metric 至 1000 并清 conntrack）+ 防火墙双 WAN 统一 NAT。实测主备切换 0% 丢包（延迟 5.8ms ↔ 8.2ms）。

---

## 三、各技术方向最终结论汇总

| 专题 | 状态 | 核心结论与实测指标 |
|---|---|---|
| **内核协议栈转发 (NAT + RPS)** | ✅ 已固化 | 默认 DPAA2 8 队列软中断集中于低核；启用 `99-xc310-rps` 跨 16 核分流 + 禁 `cpu-pw15` 深睡后，IPv4 NAT TCP 达 **上行 9.41 Gbps / 下行 9.30 Gbps（单口线速）**，双向并发 **13.8 Gbps** |
| **XDP 线速快路径** | ✅ 已固化 (v6) | `/usr/bin/xdprelay` 实测 1514B **9.855 Gbps (813 kpps)**，64B 多流 **≥2.0 Mpps**，双口聚合 **3.73 Mpps**；**30 分钟烤机转发 1.4 亿帧 0 丢包**（SFP 39.4°C）。因挂载接管网卡，采用脚本手动按需开启 + 定时自动卸载 |
| **IPv6 公网分发与 LuCI 租约** | ✅ 已固化 | 上游无 PD 场景下采用 `odhcpd hybrid` + `xc6proxy.sh` + `xc6-leasesd` + LuCI 双视图 `X6()` 补丁，实现内网 SLAAC 公网自适应前缀与 Web 租约完整显示 |
| **PPPoE 性能与多拨探测** | ✅ 已完成 | 源码级核查确认 **LX2160A DPAA2 无硬件 PPPoE 卸载引擎**；内核单会话实测 **下行 6.85 Gbps / 上行 2.61 Gbps**（受限于 ppp 发送锁）；已完成 `accel-ppp` 交叉编译与自启集成；实测当前宽带账号 BRAS 并发上限为 **3 拨** |
| **CAAM 硬件加密** | ✅ 已固化 (v5) | 开启 `CRYPTO_DEV_FSL_CAAM`（关闭 RNG 防刷屏），`AF_ALG` 实测 **SHA-256 达 687 MB/s @ 8% CPU**（纯软仅 90 MB/s） |
| **25G 端口改造与速率降档** | ⛔ 结案封存 | 修通内核 PCS 与 `dpaa2-mac` API 4.7 门控后，解码 RCW 证实本板 `SRDS_PRTCL_S1=0x16` 为纯 10G XFI（姊妹板 X200 为 `0x12`），且 `itb_phy2` 反复重配会拖死 MC/qbman，**纯 OS 层不支持 25G 或 1/2.5/5G** |
| **DPSW 硬件二层交换** | ⛔ 边界外阻塞 | `/dev/dprc.1` uapi 与 `restool` 已打通，但出厂 MC 固件/DPL 拒绝运行时创建 `dpsw` 对象；除非重刷 Flash DPL，否则维持软件网桥 |
| **DPDK 用户态驱动** | ⚠️ 验证结案 | 修复 DTB `/soc dma-ranges` 打通 SMMU/VFIO，动态 DPL + DPDK 20.11.10 双向转发 0 报错跑通，但受限于 MC 10.24 对 EQCR 消费速率仅 ~7 pps，数据面主线已由 **XDP** 替代 |
| **PCIe x8 Endpoint 实验** | ✅ 验证归档 | 修复主机根端口内存窗口、摘除 DWC 默认假 SR-IOV、重训升速至 **8GT/s × 8**，打通主机↔板卡 DRAM 双向访问（用户态 MMIO 写 380 MB/s），并借此从外部实锤板卡物理内存仅解码 6 GB |
| **BL2 逆向与 2GB 内存缺失** | ⏸️ 暂停试错 | 确认 DDR 控制器属安全世界专属（Linux 不可读写）；反汇编私有 BL2 `cal_ddr_addr_dec` 定位 `SDAM=0` 提前返回导致 `dec[]` 未配置；`w3=0` 与 `w3=1` 两版补丁均触发看门狗切副片，已用编程器恢复原厂 BL2，6 GB 容量满足现有全部需求 |

---

## 四、项目进度与固件演进时间线

- **2026-10-05**：提取并逆向比对 `d11.bin` / `d12.bin` 16MB QSPI 固件，摸清 RCW、TF-A、UEFI、MC 10.24.0、DPL、ITB 与 `0xF80000` 出厂 MAC 区布局。
- **2026-10-08 ~ 10-09（`firmware-v1` → `v4`）**：
  - 打通 Linux 内核 QSPI 读写（`mtdwr`），将 Flash 内 ITB `mac@5/6` 校正为 10G XFI；
  - 解决 UEFI `FDT_ERR_NOSPACE`（DTB 64KB 填充）、内核 6.18 MC GSR 校验拦截、串口输出及 OVS IPv6 流表验证；
  - 发布去 OVS 稳定生产版 **`firmware-v4`**，完成 NDP Proxy / `odhcpd` IPv6 自动分发、RPS 10G 线速调优、LuCI DHCPv6 租约补丁及 `pppoe-bench` 基线测试。
- **2026-10-11 ~ 10-12（25G 核查 & `firmware-v5`）**：
  - 完成 Lynx-28G / PCS / `dpaa2-mac` 内核调试与 RCW 位级解码，正式判定 25G 与低速档属 RCW 域并封存交接包；
  - 打通 SFP 光转电模块 `phylink`（`10gbase-r`）与万兆光猫 PPPoE 拨号，探明运营商账号 3 拨上限；
  - 落地 **v5 固化项**：`fsl-mc` uapi + `restool`、CAAM 硬件加密、`accel-ppp` 服务端及终版 DTB。
- **2026-10-21 ~ 10-23（构建树回拉、DPDK、XDP & `firmware-v6`）**：
  - 从 Windows 构建机完整回拉 31.8 GB WSL2 OpenWrt 构建树（`from-winbuild/`）；
  - 修复测试主机 `detest` 因 `intel_iommu=off` 引发的 Chelsio DMA 踩坏 xHCI USB 全挂故障；
  - 修复板端 DTB IOMMU 映射跑通 DPDK 控制面，进而转向 **XDP 快路径** 达成 9.855 Gbps 30 分钟零丢包烤机，产出 **`firmware-v6`** 归档包。
- **2026-10-23 ~ 10-24（PCIe EP、双 BIOS/BL2 逆向 & 生产双 WAN）**：
  - 打通 PCIE5 `8GT/s × 8` Endpoint 双向通路，实测确认 6 GB 物理内存解码边界及 EPLD 双 BIOS 看门狗机制；
  - 完成 BL2 `cal_ddr_addr_dec` 反汇编与两轮补丁实测回滚，确立“单条内存插槽 1 + 脱机独立运行”规范；
  - 部署并验证生产环境 **双 WAN 自动故障转移方案**（PPPoE 主 + DHCP 备 + 静态路由）。

---

## 五、目录结构与文件索引

根目录已完成去重与归类整理，当前结构如下：

```text
LX2160A/
├── README.md                      # 项目总览、架构定案、目录索引与进度汇总（本文档）
├── docs/                          # 全部项目技术文档、进度日志、测试报告与核查归档（17 份）
├── flash-backups/                 # 原始 16MB QSPI 整片固件备份（d11 / d12 / ITB修改前备份 + 校验和）
├── bios-patch-2026-10-23/         # CH341A 编程器双片 BIOS 16MB/64KB 备份与补丁实验镜像（48.1 MB）
├── bl2-re/                        # 厂商私有 BL2 提取、反汇编与 cal_ddr_addr_dec 逆向分析
├── boot-logs/                     # 板卡串口完整启动日志（DIMM 插槽 1 正常启动记录）
├── kernel-backup-2026-10-23/      # 内核镜像备份（6.18.55 生产内核 & 5.10 LSDK 内核，59.2 MB）
├── firmware-v1/ ~ firmware-v3/    # 早期迭代固件镜像（UEFI 引导验证、DPAA2 驱动、OVS 实验）
├── firmware-v4/                   # 稳定路由基线镜像（去 OVS、RPS 10G 线速、IPv6 分发与 LuCI 租约修复）
├── firmware-v5/                   # 硬件加速版镜像（集成 CAAM 加密、restool/uapi、accel-ppp、终版 DTB）
├── firmware-v6/                   # 最新归档镜像（在 v5 基础上注入 xdprelay 与定时安全启停脚本，未刷盘但板上已装）
├── dpdk-p1/                       # DPDK 20.11/24.11 适配、IOMMU 修复 DTB、XDP 压测脚本与 30min 烤机日志
├── pcie-ep/                       # PCIe x8 Gen3 Endpoint 工具源码（epcfg / dspi2_epld）、DTB 与联调记录
├── handoff-25G-lynx-backport/     # 【已封存】25G Lynx-28G 内核补丁、测试 DTB 与多版诊断 vmlinux（198.4 MB）
├── packages/                      # 独立交叉编译软件包与源码归档
│   └── accel-ppp/                 # accel-ppp aarch64 编译产物与 accel-ppp / libucontext 源码包
├── repo/                          # 本地 OpenWrt aarch64_generic APK 软件源包仓库（9.1 MB，122 包）
├── tools/                         # 运维、串口交互（sercmd）、打流跑分（pppoe-bench/probe）、DTB/RCW 等工具集（272 文件）
├── work/                          # ITB 10G 修正版固件（new_fw.bin）、ITB DTS/DTB 源文件及早期启动日志
└── from-winbuild/                 # 从构建机回拉的完整 WSL2 OpenWrt 源码构建树归档（31.8 GB，74万+文件）
```

---

## 六、核心文档分类导航

### 1. 现状定案与生产运维（优先阅读）
- [`docs/板卡设计运行状态结论.md`](docs/板卡设计运行状态结论.md) —— 脱机独立运行定位、长期 GRUB 配置建议、**单条 DIMM 必须插槽 1** 实测结论
- [`docs/双WAN故障转移方案.md`](docs/双WAN故障转移方案.md) —— 现网 `eth1` LAN + `eth2` PPPoE 主 + `eth3` DHCP 备自动切换与静态路由运维手册
- [`docs/会话结论-2026-10-23.md`](docs/会话结论-2026-10-23.md) —— 双 BIOS 看门狗 + EPLD 协议、DDR 6GB 解码实锤、PCIe EP `8GT/s × 8` 结论汇总
- [`docs/上下文快照-2026-10-21.md`](docs/上下文快照-2026-10-21.md) —— 连接凭据、高频防坑纪律与 v4/DPDK 阶段快照

### 2. 开发主线与版本固化记录
- [`docs/开发进度-XC310-OpenWrt.md`](docs/开发进度-XC310-OpenWrt.md) —— **全周期主线工程日志（§1 ~ §29.8）**，记录从首刷到 XDP 固化的完整排障细节
- [`docs/v5-固化清单-2026-10-12.md`](docs/v5-固化清单-2026-10-12.md) —— v5 固件变更（uapi、CAAM、`accel-ppp`、终版 DTB）与复现步骤
- [`firmware-v6/README.md`](firmware-v6/README.md) —— v6 XDP 快速转发固化包说明与安全启停规范
- [`from-winbuild/README-回拉清单.md`](from-winbuild/README-回拉清单.md) —— 31.8 GB OpenWrt 构建树回拉清单与校验记录
- [`docs/开发计划-LX2160A-v5固件-硬件红利榨取路线.md`](docs/开发计划-LX2160A-v5固件-硬件红利榨取路线.md) / [`docs/开发计划-LX2160A-OpenWrt-OS层.md`](docs/开发计划-LX2160A-OpenWrt-OS层.md) / [`docs/README-OpenWrt-LX2160A.md`](docs/README-OpenWrt-LX2160A.md) —— 各阶段规划与 PPPoE 硬件卸载源码取证（§12）

### 3. 性能基线与稳定性报告
- [`docs/测试报告-LX2160A-v4固件性能基线-2026-10-10.md`](docs/测试报告-LX2160A-v4固件性能基线-2026-10-10.md) —— RPS 10G 线速 NAT、SMP 算力、`pppoe-bench` 单会话跑分报告
- [`docs/XDP-稳定性-30min.md`](docs/XDP-稳定性-30min.md) —— XDP 10G 线速 30 分钟（1.4 亿帧零丢包）烤机与温升报告
- [`docs/本机USB挂死定位与IOMMU修复.md`](docs/本机USB挂死定位与IOMMU修复.md) —— 测试机 `detest` 开启 Intel IOMMU 修复高速打流下 xHCI 崩溃记录

### 4. 硬件/底层专题研究与归档
- [`docs/LX2160A_固件对比分析文档.md`](docs/LX2160A_固件对比分析文档.md) —— 16MB QSPI Flash（`d11` vs `d12`）完整分区映射与结构逆向
- [`bl2-re/分析结果.md`](bl2-re/分析结果.md) —— 私有 BL2 `cal_ddr_addr_dec` 反汇编与 8GB 内存少 2GB 根因推演
- [`pcie-ep/STATUS.md`](pcie-ep/STATUS.md) —— PCIE5 Endpoint `8GT/s × 8` 双向通路、BAR/ATU 配置与外部物理内存探测记录
- [`dpdk-p1/FINDINGS.md`](dpdk-p1/FINDINGS.md) / [`dpdk-p1/DPDK-20.11-构建与运行配方.md`](dpdk-p1/DPDK-20.11-构建与运行配方.md) / [`dpdk-p1/恢复与下一步.md`](dpdk-p1/恢复与下一步.md) —— DPDK + VFIO + 动态 DPL 攻关全记录
- [`docs/归档-XC310-SFP-10G-PPPoE-2026-10-12.md`](docs/归档-XC310-SFP-10G-PPPoE-2026-10-12.md) —— SFP `phylink` 使能、I2C 排查、10G PPPoE 拨号与 BRAS 并发上限探测
- [`docs/归档-XC310-25G内核调试-2026-10-11.md`](docs/归档-XC310-25G内核调试-2026-10-11.md) / [`docs/核查-XC310-25G-10G切换验证与内核回迁工单-2026-10-11.md`](docs/核查-XC310-25G-10G切换验证与内核回迁工单-2026-10-11.md) / [`docs/核查-端口速率支持与软件协商-LX2160A.md`](docs/核查-端口速率支持与软件协商-LX2160A.md) —— 25G 及多速率协商取证结案文档

---

## 七、待办事项与运维纪律

### 1. 可选后续事项（非阻塞，现网已稳定）
- [ ] **GRUB 默认项巡检**：长期脱机运行建议确认板载 ESP `grub.cfg` 默认指向常规内核（而非实验室 PCIe EP 内核）。
- [ ] **`accel-ppp` 多会话压测**：服务端已在板就绪，若未来用作 BNG 场景可补充 8+ 并发会话吞吐测试。
- [ ] **BL2 2GB 内存补全（纯研究线）**：仅在静态完全逆向清 `SDAM` 与 `dec[]` 写寄存器逻辑后再评估，严禁盲刷试错。

### 2. 核心防坑铁律
1. **硬件插槽**：单根 8GB 内存条必须插在 **DIMM 插槽 1**。
2. **保护出厂区**：任何 QSPI 编程器刷写操作必须保护 `0xF80000` 出厂 MAC/SN 配置块，并保留 `flash-backups/` 与 `bios-patch-2026-10-23/` 基线备份。
3. **内核与 DTB 构建**：OpenWrt 内核镜像必须经 `make target/linux/install` 生成（手动 `objcopy` 会破坏 EFI Stub 导致卡 GRUB）；替换 ESP DTB 必须加 `dtc -S 65536` 填充防 `FDT_ERR_NOSPACE`。
4. **网络回环与 XDP 安全**：DAC 回环测试口严禁加入 `br-lan` 网桥；XDP 快路径严禁设为开机自启，测试一律使用带自动卸载倒计时的 `xdp-on.sh`。
5. **VFIO / DPDK 安全退出**：若在实验环境绑定 `dprc.2` 至 `vfio-fsl-mc`，重启前必须先 `killall -9 dpdk-testpmd` → 解绑 vfio → `restool dprc destroy dprc.2`，否则内核 reboot 挂死需断电。
