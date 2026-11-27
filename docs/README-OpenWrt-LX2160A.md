# LX2160A (XC310) OpenWrt 编译与部署指南

> ⚠️ **本文件为早期草案（含刷固件路线）。项目已改为"纯 OS 层、不动 BIOS/固件"，最终执行方案见《开发计划-LX2160A-OpenWrt-OS层.md》：其 §4 DPL 刷写作废，br-lan offload 改由运行时 restool 创建 DPSW 实现（无需重刷）；§12 PPPoE 硬件 offload 核查结论仍然有效。**

> 基于固件分析文档 `LX2160A_固件对比分析文档.md`（d11/d12 镜像，2023-11-23 构建，MC FW v10.24.0）。
> 目标：为 XC310（LX2160A，24×Cortex-A72，ARM64）编译 OpenWrt，实现：
> 1. **NXP DPAA2 网口驱动**（dpaa2-eth / dpaa2-mac，4×高速口 + 1×1G RJ45）；
> 2. ~~L2 线速交换 br-lan 硬件 offload~~ **【第二阶段，暂缓启用】**（§4–§6 留档，DPL 暂不加 dpsw）；
> 3. **官方 OpenFlow 软件加速**（Open vSwitch + TC flower 硬件 offload，`hw-offload`）；
> 4. **LuCI + luci-theme-argon** Web 界面。
>
> **本版新增核查（§12）：NXP 内置加速引擎对 PPPoE offload 的可行性 → 结论：不可行（硬件不支持），给出软件加速路线。**
>
> 已确认硬件配置：**启动介质 = 板载 32 GB NGFF SSD**（d11 变量识别为 TS32GMTS400I，M.2 2242 SATA，已在原启动项中）；**RAM = 16 GB DDR4 64-bit**（由 RCW/BL2 训练，OpenWrt 侧无需干预）。

---

## 0. 板卡关键事实（从 BIOS 分析继承，勿再猜测）

| 项目 | 值 |
|---|---|
| SoC | NXP LX2160A，ARM64，启动链 RCW→TF-A(BL2/BL31)→EDK2 UEFI |
| 启动方式 | UEFI → shim/GRUB → Linux（无传统 U-Boot） |
| 启动介质 | 板载 **32 GB NGFF SSD**（TS32GMTS400I，M.2 2242 SATA，d11 Boot 项已含）|
| 内存 | **16 GB DDR4 64-bit**（RCW/BL2 训练；`free -g` 应≈15 GB+） |
| 控制台 | PL011 `ttyAMA0` @ 0x21c0000，**115200 8N1** |
| DTB 参考 | `fsl,lx2160a-rdb`（镜像 0xF00000 处已内置一份） |
| 端口 | mac@3/4 = 10G XFI SFP+；mac@5/6 = 25G（可按 §8 方案改 10G）；mac@12 = 1G RJ45 SGMII+PHY |
| MAC | `30:B9:30:00:00:05~08`，出厂块在 flash **0xF80000**（刷写时必须逐板保护） |
| MC FW | FIT @ 0xA00000，v10.24.0 |
| DPL/DPM | 第二 FIP TOC（0x0CE000），DPL @ **0x0CE178**（0x6418 B），DPM @ 0x0D4590 |
| ITB 板级配置 | 标准 FDT @ 0xE00000，1080 B，决定各 dpmac 速率/autoneg |
| 安全启动 | 未启用、无签名 → 镜像补丁路线成立 |
| 基线 | 一切修改以 **d12.bin**（干净出厂镜像）为基线 |

> 重要：现有 DPL 只有 `dpni/dpmac` 对象，**没有 DPSW（DPAA2 Switch）对象**。br-lan L2 线速 offload 需按 §4 修改 DPL 并重刷固件——**第二阶段再实施，本版不开放**；本版 OpenFlow/TC offload（§7）直接作用于 dpni 口的 `hw-tc-offload`，不依赖 DPSW。

---

## 1. 编译环境

- 主机：Ubuntu 22.04 / Debian 12 x86_64（或 WSL2），≥64 GB 磁盘，`nproc` 全开。
- 依赖：

```bash
sudo apt update
sudo apt install -y build-essential clang flex bison g++ gawk \
  gcc-multilib g++-multilib gettext git libncurses-dev libssl-dev \
  python3 python3-setuptools rsync swunc  unzip zlib1g-dev file wget \
  device-tree-compiler
```

- OpenWrt 版本选择（关键）：`dpaa2-switch`（DPSW 的 DSA/switchdev 驱动）于 Linux **v6.10** 进入主线。
  - **推荐：OpenWrt master/snapshot**（内核 6.12，原生含 DPAA2 Switch）；
  - 若坚持 24.10 stable（内核 6.6）：需回合 `dpaa2-switch` 内核补丁系列，不推荐新手。

```bash
git clone https://git.openwrt.org/openwrt/openwrt.git
cd openwrt
git checkout master        # 或 v25.x 稳定分支
./scripts/feeds update -a
./scripts/feeds install -a
```

---

## 2. menuconfig 基础选择

```bash
make menuconfig
```

- **Target System**: `ARMv8-based`（armsr/armv8，UEFI 启动，与板子的 EDK2 匹配）
- **Subtarget**: `Armv8 Platform with UEFI`（generic）
- **Target Images**: 勾选 `tar` + `Ext4`（`image-sdcard.img.gz` / EFI ext4），`gzip images`
- **Image Builder / GRUB**：armsr 生成的 ext4 镜像自带 EFI System 分区（BOOT/GRUB），与本板 shim/GRUB 启动链兼容。

### 2.1 内核配置（menuconfig → Kernel Configuration）

```
Bus support:
  CONFIG_FSL_MC_BUS=y          # fsl-mc 总线（MC 对象枚举）
  CONFIG_FSL_MC_DPIO=y         # DPIO 对象

Network device drivers → DPAA2:
  CONFIG_DPAA2_ETH=y           # dpni 网卡驱动
  CONFIG_DPAA2_MAC=y           # dpmac PHY/链路层
  CONFIG_DPAA2_PTP_CLOCK=y     # PTP 时钟
  CONFIG_DPAA2_SWITCH=y        # DPSW L2 线速交换（DSA/switchdev）—— 本版可暂不启用（二阶段）

Networking options:
  CONFIG_NET_DSA=y             # DSA 核心（dpaa2-switch 依赖）
  CONFIG_NET_SWITCHDEV=y       # ★ switchdev：br-lan/VLAN 硬件 offload 前提
  CONFIG_PFCE128? 不需要

Traffic control（OVS/TC offload 前提）:
  CONFIG_NET_CLS=y
  CONFIG_NET_CLS_MATCHALL=y
  CONFIG_NET_CLS_U32=y
  CONFIG_NET_CLS_FLOWER=y      # ★ OpenFlow→TC flower 硬件下发
  CONFIG_NET_ACT_MIRRED=y
  CONFIG_NET_ACT_VLAN=y
  CONFIG_NET_ACT_GACT=y
  CONFIG_NET_ACT_PTYPE? 无（用 flower）

Netfilter (flowtable offload，可选):
  CONFIG_NF_FLOW_TABLE=y
  CONFIG_NF_FLOW_TABLE_IPV4=y
  CONFIG_NF_FLOW_TABLE_IPV6=y

Open vSwitch datapath:
  CONFIG_OPENVSWITCH=y
  CONFIG_OPENVSWITCH_VXLAN/GRE/GENEVE 按需
```

### 2.2 LuCI 与软件包（menuconfig → LuCI / Packages）

```
LuCI  → Collections → luci  (完整)
LuCI  → Themes     → luci-theme-argon   ★（snapshot/packages feed 已收录）
       若源里未出现，手动加 feed（见下）
Network  → Open vSwitch:
  openvswitch                 # ovs-vswitchd / ovsdb-server / ovs-vsctl
  openvswitch-ovs-docker?不需要
Utilities:
  restool                     # ★ NXP DPAA2 对象管理（ls-dp/ls-sw 等），
                              #   snapshot 无此包 → 用下方自建包或外部拷贝
  ethtool, ip-full, tc（iproute2 内置）, bridge, swconfig? 不需要（DSA 走 swconfig 已废弃）
```

luci-theme-argon feed（若未收录时）加到 `feeds.conf.default`：

```
src-git argon https://github.com/jerrykuku/luci-theme-argon.git
```

```bash
./scripts/feeds update argon && ./scripts/feeds install -a -p argon
```

`restool` 自建包（如仓库无现成包）：

```
package/utils/restool:
  源码 https://github.com/NXP/dpaa2/restool（或 QorIQ SDK dpaa2-eth 工具链）
  meson 构建；安装 /usr/bin/restool
```
或直接静态二进制拷贝进 rootfs（从 NXP QorIQ SDK 5.0 提取 `restool`）。

### 2.3 内核/驱动补丁与固件配套

- 使用 **NXP QorIQ-LSDK（Layerscape SDK）dpaa2 内核补丁**（如选 stable 回合 dpaa2-switch）：`https://github.com/NXP/qoriq-linux` 对应分支，cherry-pick `dpaa2-switch.c` 系列。
- MC FW 保持 **v10.24.0**（刷在 flash 0xA00000，勿动）；内核 DPAA2 驱动需与 MC API 版本匹配（6.12 内核支持 MC 10.x API，兼容）。
- DTB：内核自带 `fsl-lx2160a-rdb.dts` 已含 `fsl-mc` dprc 节点，与板级 ITB/UEFI 枚举兼容。若自定义 DPL 加了 DPSW，Linux 侧 DTB 通常**无需改**（对象经 fsl-mc 总线动态枚举）。

---

## 3. 编译

```bash
make -j$(nproc) V=s 2>&1 | tee build.log
# 产物：
# bin/targets/armsr/armv8/openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz
```

首次编译失败常见项：
- `dpaa2-switch` 依赖 `NET_DSA/switchdev` 未开 → 回 §2.1；
- argon 主题缺 `luci-lib-base` 依赖 → `./scripts/feeds install -a` 重装。

---

## 4. ★【第二阶段】DPL 改造：加入 DPSW（L2 线速交换的核心步骤，本版暂缓）

### 4.1 原理

XC310 的 25G/10G 端口由 DPAA2 对象化：`dpmac↔dpni`。要让 br-lan 在硬件内转发（线速、不占 CPU），DPL 必须包含 **DPSW** 对象：

```
dpmac@3 ──┐
dpmac@4 ──┼── dpsw (L2 switch, VLAN/ACL 线速转发) ── dpni@0 (CPU 口, 仅收发 trap/miss 流量)
dpmac@5 ──┤
dpmac@6 ──┘
mac@12(RJ45) 保持独立 dpni，或一并接入 dpsw
```

### 4.2 制作 dpl.dts → dpl.bin

提取当前 DPL 参考（从 d12.bin）：DPL 是 NXP 容器（头 `dpl-version`），建议直接按 NXP `dpl.dts` 模板重写。核心片段：

```dts
/dts-v1/;
/ {
    dpaa2-objects {
        #address-cells = <1>;
        #size-cells = <1>;
        list = <&dprc1 &dpbp1 &dpio1 &dpio2 &dpsw1
                &dpmac3 &dpni3 &dpmac4 &dpni4
                &dpmac5 &dpni5 &dpmac6 &dpni6
                &dpmac12 &dpni12>;

        dprc1: dprc {
            /* 容器对象，含 children */
        };
        dpbp1: dpbp { frame_qid = <2>; };
        dpio1: dpio { num_frames = <64>; q_man_base = <0>; channel_id = <0>; };
        dpio2: dpio { num_frames = <64>; q_man_base = <32>; channel_id = <1>; };

        /* ★ L2 线速交换机对象 */
        dpsw1: dpsw {
            dprc = <&dprc1>;
            num_ports = <4>;            /* 按接入的 dpmac 数调整 */
            mac_aging = <120000>;       /* 硬件 MAC 地址表老化 ms */
            fwd_mode = "forward";
            /* VLAN/泛洪策略：缺省 unknown unicast 泛洪到 CPU+成员口 */
        };

        /* CPU 侧：dprc 下挂 dpni 用于 trap 流量 */
        dpmac3: dpmac { eth_if = "xfi"; compat = "fsl,dpmac.0x13"; };
        dpmac4: dpmac { eth_if = "xfi"; compat = "fsl,dpmac.0x14"; };
        dpmac5: dpmac { eth_if = "xfi"; compat = "fsl,dpmac.0x15"; }; /* 改10G后 xfi，见4.4 */
        dpmac6: dpmac { eth_if = "xfi"; compat = "fsl,dpmac.0x16"; };
        dpmac12: dpmac { eth_if = "sgmii"; compat = "fsl,dpmac.0x1c"; };

        /* dpmac 通过 &dpsw1 的 port 连接，dpni 只留一个 CPU 口 */
        dpni3: dpni { dprc = <&dprc1>; link_speed = <10000>; }; /* 示例：按实际拓扑 */
    };
};
```

> 精确写法以 NXP SDK `ls2_dpl` 样例 + `restool` 文档为准。用 SDK 工具链转换：

```bash
dtc -I dts -O dtb dpl.dts -o dpl.dtb
dpl-merge dpl.dtb dpl.bin        # NXP QorIQ SDK / mc-utils 提供的容器工具
```

### 4.3 回写 16 MiB 镜像（以 d12.bin 为基线）

DPL 条目在第二 FIP TOC（0x0CE000）中登记：offset=0x0CE178、size=0x6418。

```bash
cp d12.bin new_fw.bin
# 情况A：新 dpl.bin 长度 ≤ 0x6418 → 填充 0xFF 后原位回写
dd if=dpl.bin of=new_fw.bin bs=1 seek=$((0x0CE178)) conv=notrunc
# 情况B：新长度不同 → 同时改 TOC 条目中的 size/offset 字段（32B 表项，见 §9 魔数），
#        推荐 fiptool：
#        dd 提取 FIP 区域→ fiptool unpack/replace --dpl dpl.bin → 回写 0x0CE000 区
```

同步校验/更新 DPM（0x0D4590）：若新增 dpsw 对象，DPM 容器内对象权限表也要重打包（`dpm-merge`）。

### 4.4 顺带完成 25G→10G（可选，按分析文档 §8）

编辑 ITB（0xE00000，1080 B FDT）：

```bash
dd if=new_fw.bin of=board_info.dtb bs=1 skip=$((0xE00000)) count=1080
dtc -I dtb -O dts board_info.dtb > board_info.dts
# mac@5/mac@6: enet_if="DPMAC_ETH_IF_XFI"; link_type="MAC_LINK_TYPE_FIXED";
#              pcs_autoneg="off"; serdes_cfg="sfi"; fec_mode="none";
dtc -I dts -O dtb board_info.dts -o board_info_new.dtb
```

⚠️ 字符串长度变化会平移 FDT 内部偏移，**必须整块回写**（先擦该 64 KB 块区域为 0xFF）：

```bash
dd if=/dev/zero of=new_fw.bin bs=1 seek=$((0xE00000)) count=1080 conv=notrunc   # 实际擦除语义=0xFF
dd if=/dev/zero ... 之后: printf '\xff'... → 用 0xFF 填充后再 dd 写入新 dtb
```

若 mac@5/6 的 SerDes lane 协议仍为 25G 组，还需按 LX2160A 手册用 NXP RCW 工具重生成 RCW 并替换 0x0 区域（PBR 前 4 字节签名 `55AA55AA` 保持）。**只改 ITB 不改 RCW 会导致链路不协商**。

### 4.5 刷写

```bash
# 1) 先备份板上整片 16 MiB（编程器或 Linux 下）
flashrom -p linux_mtd -r backup_stock.bin     # 若 SoC QSPI 驱动支持
# 2) 刷入新镜像
flashrom -p linux_mtd -w new_fw.bin
```

- 无编程器时：可走 UEFI Shell（d11 变量含 UEFI Shell 启动项）+ QSPI 刷写工具，或外置 CH341/编程器（SOIC/WSON 焊盘，量产推荐）。
- **0xF80000 出厂块逐板保护**：用原板 dump 提取 0xF80000–0xF81000，刷写前合并回新镜像，否则 MAC/SN 丢失。
- 建议先在 Linux 内用 `restool` 做 DPL 热替换验证概念（部分平台支持 `dprc` 动态拆组），再固化到 flash；若不支持动态则必须刷写。

---

## 5. 部署 OpenWrt 到 XC310（启动介质已确认：板载 32 GB NGFF SSD）

板子无 U-Boot，走 **UEFI/GRUB**，16 MiB QSPI 装不下 OpenWrt → 使用**板载 32 GB NGFF SSD**（d11 变量已识别为 TS32GMTS400I，即原 SATA SSD 启动项 Boot0001；16 GB DDR4 由 BL2/RCW 训练，无需干预）。32 GB 空间对 OpenWrt（rootfs 数百 MB）充裕，可另留分区放日志/抓包。

1. PC 上解压镜像写入 SSD/SD：

```bash
gunzip -k openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz
dd if=openwrt-armsr-armv8-generic-ext4-combined-efi.img of=/dev/sdX bs=8M status=progress
sync
```

2. 接串口 `ttyAMA0 115200`，上电进 UEFI Setup（或按 d11 的 BootOrder 直接引导 SSD）：
   - 若 UEFI 未识别新盘：开机进 UEFI Setup → Boot 选项选 SSD 上的 `EFI/BOOT/BOOTAA64.EFI`（OpenWrt armsr 镜像自带 GRUB EFI，可兼容板子的 shim/GRUB 链）。
   - Secure Boot 本板未启用，无需签名；若将来启用需重签 GRUB/内核。
3. 首次启动进 failsafe（按键）→ 修改密码与 LAN。

---

## 6. ★【第二阶段】br-lan L2 线速 offload 配置（DPSW + switchdev，本版暂缓）

> **本版不执行**（依赖 §4 的 DPL 重刷）。留档备用。

### 6.0 本版（第一阶段）网络形态

不改 DPL 时，现有 DPL 的每个 `dpni` 直接枚举为独立 netdev（`eth0`…，对应 mac@3/4/5/6、mac@12）：

- br-lan 为**纯软件桥接**（CPU 转发，L2 offload 关闭）；
- 每口仍可单独开启 `hw-tc-offload`，供 §7 的 OVS/flower 加速与 §12 的 PPPoE 分类分流使用；
- `/etc/config/network` 按实际 dpni netdev 名配置即可（`ip link` 观察 + `dmesg | grep dpni`）。

刷写新 DPL（二阶段）后，`restool ls-sw` 应列出 dpsw，Linux 枚举为 DSA 交换机：CPU 口 `dpnn`（或 `eth0`，随内核命名），用户口 `swp0…swpN`。

`/etc/config/network`：

```
config device
        option name 'br-lan'
        option type 'bridge'
        list ports 'swp0'      # mac@3  10G SFP+
        list ports 'swp1'      # mac@4  10G SFP+
        list ports 'swp2'      # mac@5  (10G改造后)
        list ports 'swp3'      # mac@6  (10G改造后)
        list ports 'swp4'      # mac@12 1G RJ45（如接入 dpsw）

config interface 'lan'
        option device 'br-lan'
        option proto 'static'
        option ipaddr '192.168.1.1'
        option netmask '255.255.255.0'
        option ip6assign '60'
```

验证硬件转发路径（线速判据：CPU 口计数不随转发包数增长）：

```bash
ip link show dev swp0 type dummy? 无 —— 直接：
ethtool -i swp0                 # driver: dpaa2_switch 即 DSA 口生效
devlink dev show                # auxiliary dpaa2 对象
bridge link show br0? → ip link show br-lan; bridge vlan show
# 打流（PC↔PC 经两 swp 口互 ping/T-Rex），观察：
ethtool -S dpni0 | grep -i rx   # CPU trap 计数应≈0 → L2 全硬件转发
dmesg | grep -iE 'dpaa2|dpsw|fsl-mc'
restool ls-dp && restool ls-sw
```

VLAN 硬件 offload（switchdev VLAN，线速隔离）：

```bash
bridge vlan add dev swp0 vid 100 pvid untagged
bridge vlan add dev swp1 vid 100
# 内核经 DSA 自动下发到 DPSW 硬件 VLAN 表，无需软件参与
```

---

## 7. ★ OpenFlow 加速（Open vSwitch + TC flower 硬件 offload）

### 7.1 起 OVS（OpenWrt 官方包）

```bash
/etc/init.d/openvswitch enable
/etc/init.d/openvswitch start
ovs-vsctl show
```

> **核查结论（影响本节，勿凭旧印象）**：主线的 `dpaa2-eth`（dpni 口）`ndo_setup_tc` 仅支持 **MQPRIO + TBF**（队列映射与限速进硬件），**不支持 cls_flower**；**flower 硬件 offload 只存在于 `dpaa2-switch-flower.c`（DPSW）**，即第二阶段。因此本版（未开 br-lan offload、DPL 无 dpsw）OVS 以**软件 datapath** 运行：OpenFlow 完全可用，但 `hw-offload` 生效流数为 0。dpni 口的真实硬件加速 = checksum/TSO/VLAN filter + mqprio/TBF（见 7.4）。

### 7.2 OVS bridge 接入 DPAA2 口（软件 datapath 起步）

```bash
ovs-vsctl add-br br0
ovs-vsctl add-port br0 eth0        # dpni netdev 名以实际枚举为准
ovs-ofctl show br0

# 连接 OpenFlow 控制器
ovs-vsctl set-controller br0 tcp:192.168.1.100:6653
ovs-ofctl dump-flows br0

# 提前打开 hw-offload 开关（无害；第二阶段 DPL 加 dpsw 后自动开始生效）
ovs-vsctl -- set Open_vSwitch . other_config:hw-offload=true
```

软件路径优化（本阶段的主要"加速"来源）：
- OVS 内核 datapath 本身是 megaflow 缓存，首包用户态、后续内核快速路径；
- dpni 多队列（每 dpni 多 FQ）+ IRQ 绑核（24×A72 优势）：`echo ... > /proc/irq/*/smp_affinity`；
- `ethtool -L eth0 combined N`、`ethtool -K eth0 tso on rx-checksum on`。

### 7.3 第二阶段（DPSW 就绪后）的 flower 硬件 offload

前提：§4 完成 + `CONFIG_DPAA2_SWITCH=y`。`dpaa2-switch-flower` 支持键（已核查源码）：
**etherType / src/dst MAC / VLAN / src/dst IPv4·IPv6 / L4（TCP·UDP）端口**，动作：转发/重定向/丢弃/计数/改 MAC/VLAN。

```bash
ovs-vsctl -- set Open_vSwitch . other_config:hw-offload=true
/etc/init.d/openvswitch restart
ovs-ofctl add-flow br0 "table=0,priority=100,in_port=1,dl_vlan=100,actions=output:2"
tc filter show dev swp0 ingress        # 期望 in_hw
ovs-appctl dpctl/dump-flows type=offloaded
```

超出上述键集（IPv6 ext hdr、ct 状态、mpls、**PPPoE 头**、多表/reg 动作）不会进硬件，属正常回退。

### 7.4 dpni 口当前可真实落硬件的 tc 加速（无需 DPSW）

```bash
# 限速（TBF）与队列优先级（MQPRIO）经 ndo_setup_tc 直接写 DPNI 硬件整形器：
tc qdisc add dev eth0 root tbf rate 8gbit burst 2mb latency 10ms
tc qdisc add dev eth0 root mqprio num_tc 4 map 0 1 2 3 queues 4@0 4@4 4@8 4@12 hw 1
```

### 7.5 OVS-DPDK（备选）

若要绕开内核在 dpni 上跑纯用户态 OpenFlow：OVS-DPDK + DPAA2 PMD（dswp/dpni，需 VFIO/fsl-mc bus driver 接管 + DPDK qoriq 分支交叉编译）。OpenWrt 无官方包，需自建，24 核下轮询模式吞吐最高，但部署复杂度显著上升——留作评估项，不在本文主线。

---

## 8. LuCI 与 argon 主题

- 访问 `http://192.168.1.1`，默认无密码/需先设密码：`passwd root`。
- 启用 argon：
  - LuCI → 系统 → 主题 → 选 `Argon`；
  - 或：

```bash
uci set luci.main.mediaurlbase=/luci-static/argon
uci commit luci
/etc/init.d/uhttpd restart
```

- 可选 `luci-app-argon-config`（若安装了 argon 的完整 feed）做毛玻璃/背景定制。
- OVS 的 Web 管理：`luci-app-openvswitch`（如有）或经 SSH 操作。

---

## 9. 验证清单（固件→驱动→交换→OpenFlow）

```bash
# 固件/总线
dmesg | grep -E "fsl-mc|dpaa2|dpsw|dpmac"     # MC 握手、对象枚举
restool ls-dp; restool ls-sw                   # 含 dpsw → DPL 改造成功
ethtool swp0 | grep "Supported link modes"     # 10G 改造后应显示 10000baseSR/LR
# L2 线速
bridge vlan show; ip -s link show dpni0        # 打流时 CPU 口计数≈0
# OVS（本版=软件datapath；flower进硬件须第二阶段dpsw）
ovs-ofctl dump-flows br0                        # 本版期望值：type=offloaded 为 0 条
tc qdisc show dev eth0                          # mqprio/tbf 应显示 "offload"
# PPPoE
ifconfig pppoe-wan; ethtool -S eth1 | grep -iE 'rx_frames|csum'
# LuCI
curl -s http://192.168.1.1 | grep -i argon
```

---

## 10. 风险与回退

| 风险 | 对策 |
|---|---|
| DPL 改坏 → BL2/UEFI 挂死无网 | 编程器救砖；始终保留整片备份（原 d12.bin 即砖石基线） |
| ITB/RCW 不一致（改了 ITB 没改 RCW） | mac@5/6 无链路；两者必须成对修改 |
| TOC 表项 size 未同步 | 第二 FIP 加载失败；回写时校验 0x0CE000 表项 offset/size/校验和 |
| 0xF80000 被覆盖 | MAC/SN 丢失；刷写前从本板备份提取该块合并回新镜像（分析文档 §6 亦提示该区有被运行期当 scratch 写的缺陷，刷写前先 dump） |
| dpaa2-switch 内核缺失（用 24.10） | `CONFIG_DPAA2_SWITCH` 无此符号 → 换 master/snapshot 或回合补丁 |
| hw-offload 无效（filter 无 in_hw） | **主线 dpni 根本不支持 flower offload（仅 mqprio/TBF）**；flower 只走 DPSW（二阶段）且键集有限（§7.3）；PPPoE 键全系不支持（§12） |
| Secure Boot 将来启用 | 本文镜像补丁路线失效，需签名 FIP/GRUB/内核 |

**回退**：`flashrom -w d12.bin`（或本板出厂备份）即可恢复原始启动链；OpenWrt 在独立 SSD/SD，拔下即回到原固件状态。

---

## 11. 附录：本次改动涉及的 flash 偏移速查

```
0x0CE000  第二FIP TOC（DPL/DPM 表项，改 size 需同步）
0x0CE178  DPL.bin   ← §4 新 dpsw 对象
0x0D4590  DPM.bin   ← 随 DPL 重打包
0x0E0000? 无—— ITB 在 0xE00000 ← §4.4 25G→10G
0xA00000  MC FW v10.24.0（保持不动，内核驱动与之版本匹配）
0xF00000  Linux DTB fsl,lx2160a-rdb（OpenWrt 用自己 rootfs 内 DTB，此处仅 UEFI/PXE 用）
0xF80000  ★ MAC×4 + SN + XC310（逐板保护）
```

---

## 12. ★ PPPoE offload 可行性核查（NXP 内置加速引擎）——结论：**硬件不可行**

### 12.1 核查依据（Linux mainline master 源码取证，2026-10）

| # | 取证点 | 结果 |
|---|---|---|
| 1 | `dpaa2-eth.c`（dpni 口）`ndo_setup_tc` 支持类型 | 仅 **TC_SETUP_QDISC_MQPRIO / TC_SETUP_QDISC_TBF**；无 flower；全文件 `pppoe` 引用 = 0 |
| 2 | dpni 硬件 features | `RXCSUM / IP_CSUM / IPV6_CSUM / SG / HIGHDMA / HW_TC / TSO / HW_VLAN_CTAG_FILTER` —— 无 PPPoE 相关 |
| 3 | `dpaa2-switch-flower.c`（DPAA2 唯一 flower 硬件 offload，依赖 DPSW） | 支持键 = etherType、src/dst MAC、VLAN、IPv4/IPv6 地址、TCP/UDP 端口；**无 `FLOW_DISSECTOR_KEY_PPPOE`** |
| 4 | 主线 PPPoE offload 框架本身 | 存在：`cls_flower` 有 `TCA_FLOWER_KEY_PPPOE_SID`、flow_dissector 解析 PPPoE 头 —— 但实现驱动仅 nfp 等少数网卡，DPAA2 全系不在列 |
| 5 | CAAM 加密引擎（`caamalg.c`/`caamalg_qi.c`） | grep `tls` = 0，无 kTLS；CAAM 是纯 crypto（AES/SHA/IPsec aead），不碰 PPPoE 帧结构 |
| 6 | DPDMUX（LSDK 对象，主线无驱动） | 仅按 **EtherType/VLAN/MAC** 解复用，不解析 PPPoE SID，无法终结会话 |
| 7 | 历史背景 | PPPoE 硬件聚合是 **DPAA1/PFE（Fman，T 系/QorIQ 老芯片）** 时代特性；LX2160A 无 PFE 块，DPAA2 未延续该功能 |

**判定：LX2160A 不存在 PPPoE 会话终结（encap/decap + SID 表）的硬件路径，"pppoe offload" 在官方加速引擎上不可行；任何声称在此 SoC 硬件卸载 PPPoE 的方案均不成立。**

### 12.2 可行的"降级加速"（软件为主 + 硬件辅助）

1. **EtherType 分类分流**：用 dpni 多 FQ + RSS/软件 flower（`dl_type 0x8863/0x8864` 匹配、不 offload）把 PPPoE 发现帧与会话帧引到不同核处理，隔离 discovery 广播对数据面的干扰。
2. **外层卸载已在硬件**：外层以太 CRC/IP/UDP 无（PPPoE 本身无 L3 校验），WRIOP 承担收发包 DMA、TSO/RX checksum；ppp 设备侧校验和开销很小。
3. **多核软终结**：
   - 单会话 WAN 拨号（`proto pppoe`，1 个 pppoe-wan）：仅占约 1 核，24×A72 下无压力；瓶颈在转发，用 fw4 flowtable（软件 offload）旁路 netfilter。
   - 多会话 BNG（板子拨别人）：**accel-ppp**（多线程、按会话散列）替代 rp-pppoe/pppd，10G 内大 MTU 场景可达多 Gbps；25G 小包线速任何 CPU 软终结都不可能。
4. **架构替代**：若上游可谈，改 IPoE/DHCP 彻底消灭终结负载；或把 PPPoE 甩给带 HW PPPoE 的独立设备。

### 12.3 OpenWrt 落地配置（软件 PPPoE）

menuconfig 追加：

```
Kernel modules → Network Support:
  kmod-ppp  kmod-pppox  kmod-pppoe  kmod-mppe(按需)
Libraries/Utilities → Network:
  ppp, rp-pppoe（或自建 accel-ppp 包，feeds 无官方包：https://github.com/accel-ppp/accel-ppp）
```

`/etc/config/network`（WAN 拨号场景）：

```
config interface 'wan'
        option proto 'pppoe'
        option device 'eth1'        # 上行 dpni 口，按实际枚举
        option username 'xxx'
        option password 'xxx'
        option ipv6 'auto'
```

`/etc/config/firewall` 加 flowtable（软件版）：

```
config flowtable
        option name 'lan'
        list devices 'lan'
        option enabled '1'
        option offload 'sw'
```

调优：`pppoE 进程绑独立核`（`taskset`/irq affinity），`ethtool -L eth1 combined 8`，数据面 IRQ 与转发核分离。

### 12.4 与本指南其余部分的关系

- PPPoE 走 pppoe-wan 软件终结，与 §7 OVS（软件 datapath）、§7.4 dpni 硬件 mqprio/TBF 限速**可共存**：可对 pppoe-wan 出方向挂 TBF（进硬件整形器）实现线速附近限速；
- 第二阶段 DPSW 上线后，br-lan 侧 L2/VLAN/IP/L4 流进硬件，但 PPPoE 仍在 CPU —— 二者互不影响；
- 若最终验收指标要求"PPPoE 全程线速"，本 SoC 无法满足，应尽早反馈方案层面。
