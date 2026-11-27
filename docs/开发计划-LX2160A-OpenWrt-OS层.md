# LX2160A (XC310) OpenWrt 最终开发计划 —— 纯操作系统层（不改 BIOS/固件/RCW/ITB/DPL 刷写）

> 约束（本计划前提，覆盖此前 README 中 §4/§5 刷写路线）：
> - **禁止改动 16 MiB QSPI 固件**（RCW、ITB、DPL、MC FW 均保持 d12 出厂状态）；
> - 启动介质：板载 **32 GB NGFF SSD**（TS32GMTS400I，M.2 2242 SATA，UEFI Boot 项已存在）；
> - 内存：**16 GB DDR4 64-bit**（RCW/BL2 训练，OS 侧无需干预）；
> - 目标：**尽可能压榨硬件+软件加速**；**软件层面控制 25G/10G 兼容速率**。
>
> 配套参考：`README-OpenWrt-LX2160A.md`（编译细节仍有效；其 §4 刷 DPL、§5 写固件部分**作废**，以本计划 P3 替代）。

---

## 0. 可行性总览（已源码取证，Linux master 2026-10 + nxp-qoriq/restool）

| 能力 | 不刷固件能否实现 | 依据/路径 |
|---|---|---|
| DPAA2 网口驱动（dpni/dpmac） | ✅ | 主线 `dpaa2-eth`/`dpaa2-mac`，DPL 已有对象 |
| L2 线速交换 br-lan offload | ✅ **运行时建 DPSW** | restool 源码含 `dpsw_create_options`/`dpsw_destroy_options`、`dpdmux_create_options`；内核 `dpaa2-switch` 按 fsl-mc 总线动态 probe，**不要求 DPL 预置** |
| 流分类进硬件（TC flower） | ⚠ 仅 DPSW 口 | 主线 flower offload 只在 `dpaa2-switch-flower.c`（键：ethType/MAC/VLAN/IP/L4端口，**无 PPPoE 键**）；dpni 口 `ndo_setup_tc` 仅 MQPRIO/TBF |
| 硬件限速/整形 | ✅ | dpni `TC_SETUP_QDISC_TBF/MQPRIO` 直接写 DPNI 整形器（OS 层 tc 即触发） |
| checksum/TSO/RX-CSUM/VLAN filter/时间戳 | ✅ | dpaa2-eth features：`RXCSUM/IP_CSUM/IPV6_CSUM/SG/HIGHDMA/HW_TC/TSO/HW_VLAN_CTAG_FILTER`（源码已核） |
| XDP / AF_XDP 零拷贝用户态快路径 | ✅ | dpaa2-eth `ndo_bpf=dpaa2_eth_xdp`、`ndo_xsk_wakeup`（源码已核） |
| PPPoE 会话硬件终结 | ❌ **不可行** | DPAA2 全系无 PPPoE 引擎（PFE 是 DPAA1/老芯片特性）；flower 键集无 PPPoE；CAAM 为纯 crypto（`caamalg*.c` 无 TLS 支持）→ 走 P4 软件加速 |
| 软件控制端口速率/协商（1/2.5/5/10/25G） | ⚠ **OS 层机制齐备，受 RCW PLL 档位约束** | 主线已有运行时链路：phylink→`dpmac_set_protocol`+`phy_set_mode_ext`(lynx-28g 实时重配 lane)+pcs-lynx USXGMII 带内 AN（RDB dts 即用 usxgmii+aquantia 模板）。可切集合受各 bank `PLLnCR1_FRATE`（RCW 固化）约束：0x6 档={10G,USXGMII 多速率}、0x16 档=仅 25G。详见《核查-端口速率支持与软件协商-LX2160A.md》，P1 devmem 定案 |
| OpenFlow（OVS） | ✅ 软件 datapath 全功能；硬件卸载需 P3 的 DPSW | 官方 openvswitch 包 |
| LuCI + argon | ✅ | snapshot feed 收录 |

---

## P0 基线系统（1 周）

**交付**：可启动、可管理的最小 OpenWrt。

- 环境/编译按 README §1–§3（**armsr/armv8、snapshot 内核 6.12**，`CONFIG_DPAA2_ETH/MAC/FSL_MC_BUS/DPIO`）。
- 镜像 `ext4-combined-efi` 写入 NGFF SSD（README §5），UEFI 直接引导（板上已有该盘启动项；Secure Boot 未启用）。
- 集成 LuCI + `luci-theme-argon`（默认主题），串口 ttyAMA0/115200。
- 验收：`dmesg | grep fsl-mc` 枚举正常；4×高速口 + 1×RJ45 netdev 出现；`restool ls-dp` 可用（自建 restool 包，源自 nxp-qoriq/restool，注意选 MC v10 API 目录匹配固件 MC 10.24）。

## P1 网络基础调优 + 速率实测矩阵（1 周）

**调优基线**：
- `ethtool -K ethX rx-checksum on tx-checksum-ip-generic on tso on`（全硬件）；
- dpni 多队列：`ethtool -L ethX combined 8`；数据面 IRQ 绑核、队列↔CPU 映射脚本；
- 转发路径：内核 bridge + `nf_flow_table` **软件** flowtable（fw4 `option offload 'sw'`），绕开 netfilter 逐包开销；
- 24×A72 打流基准（T-Rex/iperf3/octeontx perf-profile）：记录每档包长吞吐/CPU 占用，作后续阶段对照。

**25G/10G 兼容速率定案（本计划关键实测）**：
1. `ethtool ethX`（mac@5/6 对应口）看 Supported link modes → 反映 MC/dpmac 真实能力（源头就是出厂 RCW+ITB，OS 无法伪造）；
2. 实测矩阵：25G SR / 10G SFP+ SR / 10G DAC / 2.5G·1G RJ45（mac@12 走 PHY AN，软件 `ethtool -s speed 1000/2500` 可控）× 对端固定/自协商，记录 link up、`ethtool ethX` 实际速率、dmesg phylink 日志；
3. 软件可控手段（只读/合法 set）：`ethtool -s`、phylink、`dpmac` 属性经 MC 透传；**不尝试任何绕过 MC 直接写 SerDes 寄存器的野路子**（无文档支持，且违背"不改固件语义"）。
4. 结论落档：
   - 若 10G 模块在 mac@5/6 能 AN 降速 → "软件兼容速率"达成，输出支持矩阵 + `netifd` 速率/双工固化配置；
   - 若不能 → 定案：10G 一律走 mac@3/4（出厂 XFI），mac@5/6 保持 25G；文档明确"该速率属性固化于固件，OS 层不可变"，避免后续反复。
5. **速率协商功能实现（本计划新增交付项，详见核查文档 §5）**：devmem 定案 bank VCO 档 → 自制 DTB（dpmac 节点 usxgmii/in-band-status + 打开 lynx-28g serdes）→ `CONFIG_PHY_FSL_LYNX_28G/PCS_LYNX` 入内核 → `pcs-lynx.c` advertising 补丁（支持 1/2.5/5/10G 广播，目标树 `target/linux/armsr/patches-6.12/`）→ LuCI 端口速率页 `luci-app-xc310-port`（ethtool -s 封装 + 防呆回退串口）。

**验收**：吞吐基线报告 + 速率支持矩阵表。

## P2 OVS / OpenFlow（1 周，软件 datapath 先行）

- `openvswitch` 包起 br0，dpni 口入桥；控制器 OpenFlow 1.3；
- 软件加速手段：megaflow 快速路径、dpif-netlink 多核 handler（`pmd-cpu-mask` 不适用，内核态路径靠绑核）、流表上限调优；
- **硬件配合项（现在就能落硬件）**：`tc qdisc add dev ethX root tbf rate ...` → DPNI 整形器限速（P3 前唯一的真·硬件流控）；mqprio 优先级队列同理；
- 预置 `other_config:hw-offload=true`（无害，P3 后自动开始出 `in_hw`）。
- 验收：控制器下发 10⁵ 级流表，吞吐/延迟达标；TBF 限速精度 ±5%。

## P3 br-lan L2 线速 offload —— **运行时 DPSW，不碰固件**（2 周，本计划核心）

**原理**（源码已证）：内核 `dpaa2-switch` 是普通 fsl-mc 驱动，对象**运行时出现即 probe**；restool 支持 `dpsw`/`dpdmux` 动态 create/destroy。因此：

```bash
# 开机流程（OpenWrt init.d 脚本 dpaa2-sw，全部在 OS 层）：
restool ls-dp                                   # 记录原 DPL 拓扑（备份用）
ip link set eth2 down; ip link set eth3 down    # 待入交换组的 dpni 口
restool -d destroy -s dpni.X --dprc=dprc.1      # 释放其 dpmac（destroy DPL 对象需 root dprc 权限，MC 10.24 默认允许动态拆组；失败即走回退分支）
restool -d create -s dpsw --dprc=dprc.1 --options "dpmac_id=4,dpmac_id=5,dpmac_id=6,dpmac_id=7,mac_aging=120000"
# → 内核 DSA 注册 swp0..swpN，br-lan 绑定后 L2/VLAN 进 DPSW 硬件，CPU 只收 trap/miss
```

- 组网：`/etc/config/network` DSA 端口组 br-lan（README §6 配置模板不变，只是对象来源从 DPL 改为 restool）；VLAN 用 `bridge vlan` → switchdev 硬件表；
- flower 硬件 offload 激活：P2 的 OVS/`tc filter ... skip_sw` 在 swp 口开始命中 `in_hw`（键集：ethType/MAC/VLAN/IP/TCP·UDP 端口；复杂键回退软件，属预期）；
- 持久化：init.d 开机重放"destroy+create"（DPSW 为易失对象，重启后按脚本固化）；导出 `generate_dpl`（restool 自带 `dprc_commands_generate_dpl`）核对当前拓扑；
- **回退方案**（若 MC/DPL 权限拒绝对 DPL 对象 destroy）：
  1. 改走 **DPDMUX 运行时创建**（同为 restool 动态对象）做端口聚合/分流；
  2. 仍不行为纯软件桥 + flowtable/绑核调优（P1 已达标部分即最终形态）；
  3. **不升级为刷写需求**——本计划边界内解决或如实报告。
- 验收：两 25G/10G 口对打，`ethtool -S <cpu-dpni>` 计数≈0（流量不进 CPU）＝线速成立；MAC 漂移老化、VLAN 隔离生效；重启后拓扑自动恢复；拔插链路 5s 内重收敛。

## P4 PPPoE —— 软件加速终案（2 周）

**定案前提**：硬件无 PPPoE 引擎（README §12），全部走 OS 加速：

- 场景 A（本板作 WAN，单/少会话拨号）：`kmod-pppoe + rp-pppoe/pppd`，会话绑独立核；外层 dpni 硬件 csum/TSO 生效；内层用 flowtable 让 LAN 转发旁路——**单会话 10G 大包装可达内核 ppp 路径上限（实测为准）**。
- 场景 B（本板作 BNG，多会话终结）：**accel-ppp** 多线程/会话散列（自建包，OpenWrt feeds 无）；配合 P3：把 PPPoE 会话口置于 DPSW 之后，非会话流量已被硬件分担。
- 高性能备选（时间富余才做）：
  - **AF_XDP 零拷贝自研轻终结器**（dpaa2-eth 已支持 xsk，源码核实）——按 SID 分流到 per-core 队列，绕 ppp netdev 逐包开销；
  - OVS-DPDK + DPAA2 PMD（objects VFIO 接管，与内核态接口互斥，需分组规划）。
- 硬件限速直接护住 PPPoE 出向：TBF qdisc offload 到 DPNI 整形器。
- 验收：场景 A ≥ 单流 X Gbps（P1 基线为参照）；场景 B ≥ N 会话 × 1G 稳定在线，CPU 余量 >40%；明确记录"25G 全小包头软件终结上限"实测值。

## P5 产品化与回归（1 周）

- argon 主题 + LuCI 网络/防火墙/OVS 页面按阶段裁剪发布；
- 一键脚本 `dpaa2-sw-apply`（restool 拓扑切换/回退）、`pppoe-bench`；
- 回归清单（每阶段跑）：
  1. `restool ls-dp/ls-sw` 与预期拓扑一致；
  2. 打流线速判据（CPU 计数≈0 / 软件路径 pps 基线不劣化）；
  3. `tc filter show dev swpX ingress | grep in_hw`、`ovs-appctl dpctl/dump-flows type=offloaded`；
  4. `tbf` 限速精度；
  5. 重启 50 次拓扑/配置自动恢复（运行时对象持久性专项）；
  6. PPPoE 72h 稳定性（断线重连、并发会话）。
- 文档：速率支持矩阵、DPSW 运行时操作手册、已知名限制（flower 键集无 PPPoE/IPv6ext；dpni 无 flower；PPPoE 软终结）。

## 里程碑与风险

| 里程碑 | 周 | 硬指标 |
|---|---|---|
| M0 基线可管 | W1 | SSD 启动 + LuCI/argon + 全口枚举 |
| M1 调优基线+速率定案 | W2 | 吞吐报告 + 25G/10G 矩阵结论 |
| M2 OVS/OpenFlow | W3 | 10⁵ 流表 + TBF 硬件限速 |
| M3 L2 线速 offload（OS 层） | W5 | CPU 口零计数 + 重启自愈 |
| M4 PPPoE 加速 | W7 | 场景 A/B 达标值入档 |
| M5 发布 | W8 | 回归 50 轮通过 |

| 风险 | 缓解 |
|---|---|
| restool 拒绝 destroy DPL 对象（权限/占用） | P3 回退分支①②③；先做概念验证（W3 并行） |
| 运行时 dpsw 与 MC 10.24 API 兼容性问题 | 小流量先行灰度；保留原 dpni 口作管理通道 |
| 10G 无法跑在 mac@5/6（RCW 定死） | 属预期可能结论之一；10G 走 mac@3/4；如实入文档 |
| 25G 小包软件路径 pps 上限（PPPoE） | 实测出数、给架构建议（IPoE 替代/独立 BNG），不承诺软件线速 |
| SSD 寿命（日志型负载） | 日志 tmpfs + periodic writeback |
