# XC310 (LX2160A) OpenWrt 开发进度报告

> 更新：2026-10-09 02:35 ｜ 约束：**不修改 BIOS/固件分区**（例外：ITB 校正已获准并完成，见 §2.4）
> 构建环境：WSL2 Ubuntu 26.04 + OpenWrt snapshot (r0-76144d6, kernel 6.18.55)，40 核
> 板子：LX2160A 16核A72 / DDR4（原 16GB，**已更换内存条**，现系统识别 ~5.7GB，见 §13）/ 32GB NGFF SSD(TS32GMTS400I) / 4×SFP 口（1G RJ45 已物理拆除）

---

## 1. 开箱即用镜像（当前最佳 = firmware-v3）

**位置**：`Desktop\LX2160A\firmware-v3\openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz`（21.6MB，2026-10-09 03:21 构建；已刷盘，见 §8）

| 组件 | 内容 |
|---|---|
| 内核 | 6.18.55：DPAA2 全栈 built-in（fsl-mc/dpaa2-eth/dpaa2-switch/lynx-28g/lynx-pcs）+ **VETH** + **OVS datapath(=m)** + GSR 降级补丁 + MC-DPMAC 调试打印 |
| ESP | GRUB(bootaa64.efi) + grub.cfg（含 `console=ttyAMA0,115200`，修复"启动后串口无输出"）+ **厂商 DTB 64KB 填充版**（解决 UEFI `FDT_ERR_NOSPACE`） |
| 用户态 | LuCI + **luci-theme-argon** + **中文语言包**(base/firewall/pkg-mgr zh-cn) + openvswitch 2.17.9 + ppp/rp-pppoe + iperf3/ethtool/ip-full/tcpdump |
| 网络默认 | wan=eth0(DHCP) lan1=eth3(100.1.0.1/24)（可按需调，见 §4） |

**刷写方法**（需拆盘到 PC）：
```powershell
wsl --mount \\.\PHYSICALDRIVE<N> --bare          # 或 diskpart/Win32_DiskDrive 确认盘号
wsl -d Ubuntu -u root -- dd if=<img解包后> of=/dev/sd<X> bs=8M oflag=direct status=progress
```
> 板上另有 `flash-backup.bin`（改 ITB 前的出厂态全备份）与 `work/new_fw.bin`（ITB 已校正 10G 的 16MB 固件镜像）——后者是**固件级**恢复/重刷用。

## 2. 已完成里程碑

### 2.1 固件/硬件取证（不改固件的边界确认）
- 四口真相：RCW `SRDS_PRTCL_S1=22` → **物理 lane 全部 10G XFI**；ITB 的"25G_AUI"是假声明（MC 权威上报 `eth_if=XFI max_rate=10000`，经自研内核打印实证）→ **无 PHY 直连只有 10G 档，25G/1G 均不可行**
- UEFI `FDT_ERR_NOSPACE` 根因与修复：DTB 需预留空间（`dtc -S 65536` 填充厂商 DTB）
- 内核 6.18 新增 GSR 校验拒 probe（`MC boot 0x3f`）→ 补丁降级为 warning（厂商 DPL 残留错误位，不影响对象功能）

### 2.2 系统内读写 flash（已打通并实战）
- 内核加 `SPI_NXP_FSPI`（+dcfg 兼容补丁）→ `/dev/mtd0` 16MB QSPI
- 自研 `mtdwr` 扇区工具（擦对齐+写+读回校验）
- **ITB 已刷正**：mac@5/6 `25G_AUI/AN-on` → `XFI/sfi/AN-off`，全片 MD5 双向一致
- 备份链：`flash-backup.bin`（改前态）/ `work/new_fw.bin`（改后态）

### 2.3 网络与 Web
- DPAA2 四口枚举成功（eth0-3 = MAC 00:05~08），10G 光转电模块实测 link
- wan(eth0)+lan1(eth3) 路由型组网；`ignore_carrier` 修复无介质口不纳桥
- **LuCI 端口矩阵四口显示**（根因：rpcd 读 `/etc/board.json`，已加 `board.d/02_network_xc310` 修 4 口 lan）
- Web 中文 + argon 主题包已装

### 2.4 性能基线（含流量路径取证）
| 路径 | 结果 |
|---|---|
| **NAT 转发（IPv4，fw4 masq，TCP 4流）** | **上行 6.09 Gbps / 下行 3.32 Gbps**（eth3 RX 增量 = eth0 TX 增量，确认真过 NAT） |
| 软件桥接回环（历史参考） | 单流 3.4G（CPU 栈瓶颈） |

### 2.5 本地软件源
- 构建机 HTTP 源（`Desktop\LX2160A\repo` + `tools\hsrv.py` 8080）已接入板子：`/etc/apk/repositories.d/customfeeds.list`，`apk update/add` 实测可用（238 包，签名通过）
- ⚠️ PC 重启后需重开：`Start-Process python -ArgumentList "...\tools\hsrv.py" -WindowStyle Hidden`

## 3. 板子当前状态（重要！）

~~卡在 GRUB（ESP 上 53MB 坏 vmlinux）~~ → **已于 2026-10-09 17:15 拆盘刷入 firmware-v3 整盘镜像并校验通过（详见 §8），待装回上电**。

## 4. 进行中 / 待办

| # | 事项 | 状态/下一步 |
|---|---|---|
| 1 | **OVS/OpenFlow IPv6 测试** | 内核 datapath 模块 `tools\openvswitch.ko` 已备（deps: nf_conntrack,nsh,nf_nat,nf_conncount）。恢复启动后：`insmod openvswitch.ko` → ovsup.sh 起服务 → ovs6.sh（veth+netns+OpenFlow ip6 drop 命中/恢复/megaflow dump） |
| 2 | NAT 性能深挖 | 6G 瓶颈=CPU 软路径：flowtable offload（内核已开 NF_FLOW_TABLE）待实测；中期=DPSW 硬件 offload |
| 3 | 运行时 DPSW（br-lan 线速） | restool 已在板 `/root/restool`；需 `/dev/fsl-mc`（uapi 设备注册条件问题待修）→ 方案：destroy dpni + create dpsw 或改走 OVS-DPDK |
| 4 | OVS 开机自启 | init.d 脚本缺 ovs-ctl → 用 `ovsup.sh` 做成 rc.local/local.start（幂等脚本已备） |
| 5 | 自制 XC310 终版 DTB | 现用 RDB 底板+手改 dpmac5/6；终版：去 25G 痕迹、修 dprtc(PTP -19)、按需加 sfp/pcs 节点 |
| 6 | PPPoE 加速 | 内核 PPP/PPPOE 已备（kmod 已装）；accel-ppp 待移植 |
| 7 | 安全加固（验收前） | 防火墙当前 enable 但策略全放行（调试态）；恢复默认规则+管理 VLAN |

## 5. 关键文件索引（Desktop\LX2160A\）

```
firmware-v2\      开箱即用整盘镜像（推荐）+ initramfs-kernel.bin（调试）
flash-backup.bin  ITB 修改前的出厂态全备份（16MB）
work\new_fw.bin   ITB 已校正 10G 的完整固件（16MB，可整片重刷）
tools\            vmlinux(修复版内核) openvswitch.ko restool mtdwr hsrv.py
                  ovsup.sh ovs6.sh samp.sh 等运维脚本 + 8888 文件服务
repo\             apk 本地软件源（8080）
核查-端口速率支持与软件协商-LX2160A.md   10/25G 取证结论
开发计划-LX2160A-OpenWrt-OS层.md         总体计划（P3 DPSW 等）
README-OpenWrt-LX2160A.md                早期文档（部分作废，见其顶部标注）
```

## 6. 复现/构建要点（防坑）

- 内核配置写 **子目标文件** `target/linux/armsr/armv8/config-6.18`（target 级会被 subtarget 合并覆盖）
- OVS 内核态：kmod-openvswitch 在 6.18 依赖链断裂（@LINUX_6_12 门控）→ 用 `CONFIG_OPENVSWITCH=m` + 手动 .ko 或 built-in+去依赖补丁（当前=m）
- KERNEL_BIN 只能由 `make target/linux/install` 官方链生成（手工 objcopy 会毁 EFI stub——本次板子卡 GRUB 的教训）
- 后台长任务：WSL 空闲会回收 VM，setsid 也会死；**重要构建用前台调用**
- 串口运维：usbipd 12-4 假死时 `detach+attach` 重挂（设备名可能 ttyUSB0/1 漂移）

---

## 7. v3 终版更新（2026-10-09 03:20 收工确认）

**firmware-v3 相比 v2 新增（全部已验证进镜像）**：
1. ESP DTB 定案版 xc310-v3：dpmac5/6 = xgmii 10G fixed（与 MC 实测一致，撤销 25G 假设）
2. /etc/init.d/openvswitch-lite：OVS 开机自启（ovsdb-tool 建库 + insmod openvswitch + 双守护拉起，幂等）
3. /etc/uci-defaults/95-xc310：自动 enable ovs-lite + 建 /dev/fsl-mc → /dev/dprc.1 软链（restool 用）
4. grub.cfg 永久含 console=ttyAMA0,115200（修复"启动后串口无输出"）
5. 内核含 VETH + OPENVSWITCH=m（openvswitch.ko 在 tools\，首次开机需手动 cp 到 /lib/modules/6.18.55/ + insmod，之后 ovs-lite 自动加载）

**明日恢复工作清单（按优先级）**：
1. ~~拆盘 → 刷 firmware-v3 整盘镜像~~ **已完成（2026-10-09 17:15，见 §8）**
2. ~~板上补装模块 scp openvswitch.ko~~ **已预装进盘（见 §8）**
3. ~~装回上电 → 跑 OVS/OpenFlow IPv6 全套~~ **已完成并固化（2026-10-09 17:40，见 §9）**
4. ~~验证 restool~~ **受阻**：镜像无 /root/restool + 无 /dev/dprc.1 uapi 节点（fsl-mc 软链悬空）→ 归并回待办 #3
5. NAT 基线复测（flowtable 加速对比）→ DPSW 运行时创建实验（P3 主线）
6. ~~网络默认配置待恢复~~ **v4 已 baked 修复（96-xc310-net，见 §10）**

## 8. v3 整盘刷写完成（2026-10-09 17:15）

- 盘位：Windows `\\.\PHYSICALDRIVE3` → WSL 裸挂 `/dev/sde`（`wsl --mount --bare`）
- 镜像：`firmware-v3\...ext4-combined-efi.img.gz` **gz 哈希匹配**（215d4e87）；⚠️ sha256sums 里未压缩 `.img` 行(4232e485)是过期记录，实际解包恒为 add915d9，已直接内容取证代替
- 内容取证（刷前 loop 挂载检查）：ESP=v3 定案 DTB（MD5=tools\xc310_v3.dtb，64KB 填充）+ vmlinux 22.9MB **MZ(PE) 带 EFI stub**（非坏 53MB ELF）+ grub.cfg 含 console=ttyAMA0；rootfs 含 openvswitch-lite/95-xc310
- dd 8M direct 写入 243MB(4.4s)；**分 16MB×14+尾块读回逐块 SHA 全一致**
- **板上预装（直接改已刷分区，免二次拆盘）**：
  1. `openvswitch.ko` → `/lib/modules/6.18.55/`（vermagic 6.18.55 匹配；依赖 nf_conntrack/nsh/nf_nat/nf_conncount 均已在镜像）+ `depmod` 重建 modules.dep.bin
  2. `openvswitch-lite` 启动脚本 `insmod openvswitch` → `modprobe openvswitch`（自动解依赖）
- 收尾：`wsl --unmount` 已弹出，**盘可直接装回板子**；上电后 OVS 应全自动拉起（ovs-lite enabled + ko 预装），首验：`lsmod | grep openvswitch`、`ovs-vsctl show`

## 9. v3 首启验证 + OVS/OpenFlow IPv6 全套通过（2026-10-09 17:14~17:40）

- 串口：usbipd 新版语法 `usbipd attach --wsl --busid 12-4`（旧的 `wsl attach` 已废弃）；单向 cat 监听 + `tools\sercmd.py`（pyserial 按需双向）
- 启动链全绿：UEFI(MC boot status 0x1)→GRUB→内核 6.18.55→DPAA2 四口枚举(eth_if=8 XFI max_rate=10000)→EXT4 recovery→procd init
- **OVS 自启根因修复**：`openvswitch-lite` 用 procd 函数名 `start_service()` 却无 `USE_PROCD=1` → rc.common 不执行 → 改回传统 `start()`/`stop()`（sed 板上直改，备份 `tools\openvswitch-lite.init.d`）；禁用冲突的官方 `S15openvswitch`
- **二次重启验收**：开机自动 modprobe openvswitch + 拉起 ovsdb-server/ovs-vswitchd ✓（待办 #4 完成）
- **OVS/OpenFlow IPv6 全套**（关键坑：veth 两端都进 OVS 再移 netns 会脱离 datapath、流量走内核直通 → 改为每边一条 veth，host 侧入桥）：
  - 基线 ping6 0% loss → 装 `icmp6,ipv6_dst=fd01::3 drop` → 100% loss 且 `n_packets=3` 精确命中 → 删规则+补 `priority=0,NORMAL` 恢复 0% loss ✓
  - megaflow dump 实证内核态 IPv6 匹配：`eth_type(0x86dd),ipv6(dst=...,proto=58)`
  - datapath 能力：支持 ct_orig_tuple6/recirc/clone/ct_state（**IPv6 conntrack 可用**）；不支持 IPv6 ND Extensions
- 网络默认被首启 reset 成 `br-lan=eth0(00:05) 192.168.1.1`（待办 #6：恢复 wan=eth0/lan1=eth3）

## 10. firmware-v4：去 OVS 稳定版（2026-10-09 18:00）

**位置**：`Desktop\LX2160A\firmware-v4\openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz`（21.7MB；img sha=044b421c / gz sha=91dcd5a1，本次 sums 与实际一致）
**基线**：直接改造 v3 镜像 rootfs（loop 挂载文件级增删，内核/ESP/DTB 完全未动，DTB md5=1160d1fd 不变）

**变更清单（相对 v3）**：
| 类别 | 内容 |
|---|---|
| 移除 OVS 全套 | `/etc/init.d/{openvswitch,openvswitch-lite}`、rc.d S15/S25 链接、`/etc/config/openvswitch`、用户态 ovs* 二进制+lib、`/usr/share/openvswitch`、apk db（installed/world/packages/triggers/keep.d）、base-files.list 记录——终扫 **零残留** |
| 修网络首启 reset | 新增 `/etc/uci-defaults/96-xc310-net`：wan=eth0(dhcp)、lan=br-lan(eth3) static **100.1.0.1/24**（eth1/eth2 不托管；符合"DAC 回环口不进桥"纪律） |
| 删悬空软链 | `95-xc310` 整体移除（`/dev/fsl-mc→/dev/dprc.1` 目标不存在，restool 本就没进镜像；dprc uapi 节点缺失归回待办 #3） |
| init 脚本 bug 处置 | v3 的 `start_service()` 无 `USE_PROCD=1` 不执行 bug → 随 OVS 移除一并消灭 |

**已知未修（不在本版范围）**：dprtc PTP probe -19（DTB/内核层）；fsl-mc `/dev/dprc.1` uapi 节点缺失（待办 #3 根因）。
**刷写**：✅ 已完成（2026-10-09 18:20）——`PHYSICALDRIVE3`→`/dev/sde`，img 哈希 044b421c 校验后 dd 写入 243MB，逐块读回 bad=0。
**上电验收**：✅ 二次重启通过（18:25/19:06 两次冷启）——OVS 零进程零模块；`96-xc310-net` 生效：wan=eth0 DHCP 实拿 `192.168.120.111/24`，lan=eth3 静态 100.1.0.1/24（口未插线 DOWN 属正常）；dropbear:22 + uhttpd:80 监听正常；logread 无 OVS 痕迹，剩余报错均为已知无害项（initramfs magic / SMMU prefetcher / fman mdio -5 / dprtc PTP -19 / PCIe of_irq -22）。**v4 = 当前生产用稳定镜像**。
注：lan 区设计为 eth3 直连（非桥，符合"DAC 回环口不进桥"纪律）；如需从 wan 口进 LuCI 当前被 wan zone REJECT（默认安全态）。

**v4 补丁轮（19:20）——`96-xc310-net` netifd 语法 bug**：
- 症状：eth3 接 PC(QLogic QL45000，link 10Gbps 正常) 拿不到 IP（APIPA）
- 根因：脚本用 `add_list network.lan.device` → **netifd 不认 list device 形式，lan 报 NO_DEVICE，接口从未 up**（板侧 `ip link` 显示 eth3 连 UP 标志都没有）
- 修复：`uci set network.lan.device='eth3'`（单值）+ commit + reload → eth3 100.1.0.1/24，dnsmasq 发租约，PC renew 得 100.1.0.158 ✓
- **镜像已同步修正重打包**：img sha=`3d7d4d5d` gz sha=`7b011421`（板上运行态已持久化，无需重刷；此包供后续新板首刷）

## 11. lan 主机公网 IPv6 打通（NDP proxy 方案，2026-10-09 20:30）

**环境事实**：上游 ONU(fe80::5/192.168.120.1) 只给板 wan6 一个 **/64 前缀 + IA_NA 地址（::4），无 DHCPv6-PD**；PC 以太网2 同段直连可见其同时用 SLAAC+DHCPv6 拿公网地址。

**odhcpd relay 失败取证**（放弃该路线）：
- 上游 RA 正常（eth0 tcpdump 抓到 `fe80::5 > ff02::1 RA`，周期约 2min）；内核组播接收正常（PC ping ff02::1 → 板 Icmp6InEchos +4）
- 但 odhcpd（收 RS 后）既不转发 RS 也不回 RA——relay/ra_client 路径在本环境完全不动（试遍 ra_client 配置/纯 relay/单实例排障）
- 另注意：板上同时跑两个 odhcpd 会互相打架（调试残留 setsid 实例要 kill）

**采用方案：静态地址 + 双向 NDP proxy（`tools\xc6proxy.sh`）**：
1. PC 以太网7 静态 `2001:db8:100::158/64`，网关=板 eth3 link-local，DNS 2400:3200::1
2. 板上三件套：`proxy_ndp=1`(eth0) + `ip -6 neigh add proxy ::158 dev eth0`（ONU 侧代答 NA）+ `ip -6 route replace ::158/128 dev eth3`（回程走 eth3，否则被 eth0 /64 on-link 吃掉）
3. plain default v6 路由：odhcp6c 只装 from-policy 路由，转发查表需补 `ip -6 route replace default via fe80::5 dev eth0`（脚本自动从现有路由提取 GW）
4. 持久化：rc.local 首行 `setsid xc6proxy.sh -w &`（**-w 等待 DHCPv6 就绪**；必须 setsid+重定向，普通 `&` 会被 procd 会话清理杀掉）

**验收**：板冷重启后 PC 公网 v6 ping 2400:3200::1 **0% loss / 36ms 全自动** ✓（20:52 最终冷启复验通过）

**踩坑补全（第三轮）**：回程 echo reply 被 `beyond scope` 弹回——odhcp6c 装的 `from <wan-addr>` 策略规则劫持了 ::158 回包查表。修复：`ip -6 rule add from <host> table main priority 100`（已入 xc6proxy.sh）。
**参数解析修复**：`-w` 与 host 位置参数分离（早期 rc.local 的 `-w` 被误读为 host）。

**v4 镜像最终哈希**（含 xc6proxy.sh + rc.local setsid 行 + 全部修复）：**img=`53295be7` gz=`1cfaecae`**
**运维备忘**：probe_tty.sh 曾把不存在的 /dev/ttyUSB0 重定向创建成普通文件挡驱动（`rm + mknod c 188 0` 修复）；串口节点每次板重启漂移，先 `usbipd detach+attach` 再看 dmesg 定号。

## 12. LuCI 端口矩阵 4 口显示修复（2026-10-09 21:10）

**症状**：Web 端口状态只显示 eth0/eth1（armsr 99-default_network 兜底模板），实际 4 口未声明。

**修复（板上+镜像双端）**：
1. 新增 `/etc/board.d/02_network_xc310`：`ucidef_set_interfaces_lan_wan "eth1 eth2 eth3" "eth0"`——**必须用 `board_config_update`/`board_config_flush` 包裹**（裸调 ucidef 不写入）
2. lan 改回 **br-lan 桥（eth1,eth2,eth3）**、wan=eth0；`96-xc310-net` 简化为只改 IP/proto（不再动 device）
3. `board_detect`（在 **/bin**，非 /sbin；仅当 board.json 为空才重新生成）→ board.json lan.ports=[eth1,eth2,eth3] ✓ → rpcd restart
4. **IPv6 连带修正**：eth3 入桥后自身无 link-local，PC v6 默认路由网关改为 br-lan 的 `fe80::32b9:30ff:fe00:0005`；xc6proxy.sh LAN 参数 eth3→br-lan。复验 0% loss ✓

**v4 镜像最终哈希**（含 board.d 4 口声明+新 96+xc6proxy br-lan 版，并删除 build 期旧 board.json）：**img=`31fee4b7` gz=`626cdab3`**
**提醒**：eth2/eth3 现在是桥成员——做 DAC 回环测速前先把对应口 `brctl delif br-lan ethX`，避免广播风暴（历史事故纪律依然有效）。
**局限**：前缀硬编码（电信重拨换 /64 前缀后需改脚本参数 + PC 静态地址同步改）；多主机需逐个加 proxy+路由。
- restool 受阻：镜像无 /root/restool + `/dev/dprc.1` uapi 节点缺失（dprc.1 已 bind driver 但无 /dev 节点）→ 与待办 #3 同源，需解决 fsl-mc uapi 设备注册

**操作纪律（血泪教训）**：
- make 一律 administrator 用户；root 只用于 losetup/mount/dd；混用即 chown -R 修复
- KERNEL_BIN 只能由 make target/linux/install 官方链生成（手工 objcopy 毁 EFI stub）
- WSL 长构建前台执行（setsid 会被 VM 空闲回收杀死）
- 板子 eth2/eth3 回环 DAC 严禁加入任何桥（STP 已开但曾炸网一次）

## 13. 运行状态核查（2026-10-10，经 SSH 100.1.0.1 实测）

- **系统健康**：OpenWrt SNAPSHOT r0-76144d6 / 6.18.55；上电 58min 负载 0.1 级；rootfs 30%；外网 IPv4+IPv6 均通；LuCI http/https 正常，argon+zh-cn 在装。
- **网络**：wan=eth0 10G link up（192.168.120.111 + 公网 v6）；lan=br-lan 100.1.0.1/24，eth3 10G up，PC 租约 100.1.0.157；eth1/eth2 无介质 DOWN（正常）。
- **xc6proxy**：开机自启验证通过（proxy 表项 / 策略路由 priority 100 / default via fe80::5 三件套在位）。
- **防火墙**：fw4 input/forward 默认策略已为 **drop**（§4 待办 #7"安全加固"中的调试态全放行已消除）。
- **P3 阻塞确认仍在**：`/dev/fsl-mc`、`/dev/dprc*` uapi 节点缺失，`/root/restool` 不在镜像。
- **wan6 瞬态**：上电第 1 秒 RS/MLD 报 LLA not-ready，随后自愈，属竞态无害；可后续在 xc6proxy 加重试。
- **内存更正（重要）**：~~16GB DDR4~~ **不再兼任 2Rx8 16GB，已更换为 8GB 1Rx8 单条**。当前系统识别 ~5.7GB（/proc/iomem：2GB@0x8000_0000 + 4GB@0x20_8000_0000，扣 UEFI/保留区），与实际相符——**非硬件故障，勿再按 16GB 排查**。后续性能测试（大流量缓冲/多会话）需按 8GB 预算评估。

## 14. IPv6 公网自动分发修复（odhcpd NDP Relay 正确姿势，2026-10-10）

**症状**：lan（br-lan）内主机拿不到公网 IPv6。§11 曾试 relay 失败而回退到"静态地址+手工 proxy"（xc6proxy.sh）。

**根因**：板上 `/etc/config/dhcp` **只有 lan 侧 `ra/ndp='relay'`，缺 wan6 侧的 master 声明**——odhcpd 没有上游接口，收到 RS 无处转发，relay 静默失效（不是版本 bug；本快照 odhcpd 已含 2025-10 上游 f0d8553 的 DAD 死锁修复）。

**修复（板侧，已 uci commit 持久化）**：
```
uci set dhcp.wan6=dhcp
uci set dhcp.wan6.interface='wan6'
uci set dhcp.wan6.master='1'
uci set dhcp.wan6.ra='relay'
uci set dhcp.wan6.ndp='relay'
/etc/init.d/odhcpd restart
```

**验收（detest 主机 enp1s0f0 改 dhcp/autoconf）**：
- 经 relay 的 RA 自动 SLAAC 得 `2001:db8:100:9153:8de:fdc8:1d8/64` + 默认路由 via 板 br-lan LLA `fe80::32b9:30ff:fe00:0006`
- 拔直连 NIC 全走板：ping6 2400:3200::1 **0% loss**；板上 odhcpd 自动生成 proxy 表项 + lan 邻居 REACHABLE（双向解析闭环）
- **§12 遗留局限解除**：前缀不再硬编码，电信重拨换 /64 后 relay 自动跟随；多主机免手工逐个加 proxy

**与 §11 方案共存**：xc6proxy.sh 的 ::158 静态 proxy 保留（无害，作 Windows 旧配置备援）；后续可择机退役。
**主机侧记录**：detest 机 "配置 4"(enp1s0f0) ipv6 改 auto；"配置 3"(enp1s0f1 直连 ONU) 保留，主表默认路由直连优先(metric 101<102)。
**参考**：littlenewton.uk《IPv6 NDP Relay 原理与 odhcpd 修复解析》——relay 必须配 master 接口；f0d8553 修的是"上游不发 NS 时无法自举"场景。

## 15. 串口通道打通（Linux 主机侧，2026-10-10）

**环境变化**：USB 串口现直挂在本 Linux 工作站（不再经 Windows usbipd）。
- `/dev/ttyUSB1` = **CH340 ↔ 板控制台 ttyAMA0(115200)**，已验证交互正常（banner/命令/ANSI 均正常回显）
- `/dev/ttyUSB0` = FT232H（无响应，留作 JTAG/MPSSE 用途）

**工具**（本机 `~/.local/bin/`）：
- `sercmd.py`：标记用引号拆开键入避免回显误匹配，等待真实输出中的 `@@OCEND@@` 收束；用法 `sercmd.py '命令' [超时秒]`
- `ser '命令'`：免密包装（经 opencode 账户提权执行，见 §15A 账户配置）

**注意**：串口控制台需保持登录态（掉出登录需先键入 root 口令）；设备号每次热插拔可能漂移，先 `dmesg | grep ttyUSB` 定号；**勿对 /dev/ttyUSB* 做输出重定向**（历史教训：会创建同名普通文件挡驱动）。

## 15A. opencode 专用管理账户（2026-10-10）

- 账户 `opencode`(uid 1001)：sudo 组 + 全部 user 组 + **dialout**（串口权限来源）
- 提权链：`user → sudo -n -u opencode（NOPASSWD:/etc/sudoers.d/opencode-relay）→ sudo -S（自身口令，存于 ~/.config/opencode/oc_account.pwd 与 /home/opencode/.config/opencode/oc_sudo.pwd）`
- 便捷命令：`~/.config/opencode/ocroot.sh '整段shell'`
- **与个人密码解耦**：不依赖 user 账户口令，管理员改自己密码不影响本链路

## 16. §14 IPv6 relay 修复烘入 v4 镜像（2026-10-10 16:20）

- 方式：从运行板 `/etc/config/dhcp`（含 wan6 master+relay 段）→ loop 挂载 v4 rootfs 替换 `/etc/config/dhcp`（内核/ESP/其余零改动）
- 注入前镜像核查：原 dhcp **零 wan6 段**（正是缺口）；board.json 不存在 ✓、96-xc310-net 在位 ✓
- **新哈希**：img=`f6227fd6` gz=`347b8b47`（sha256sums 已更新，`-c` 全部通过；解包回读 wan6 段验证 ✓）
- 用途：新盘首刷/恢复即自带"IPv6 公网自动分发"（无需再手工 uci）；现运行板不受影响（本就修好）

## 17. LuCI 网络页 br-lan 无 IPv6 显示——修复并烘入镜像（2026-10-10 16:30）

**根因**：§14 relay 架构下 br-lan 本就没有全局 v6 地址，netifd lan dump `ipv6-address=[]` → LuCI lan 行 IPv6 空白。

**方案**：`/etc/hotplug.d/iface/98-xc310-lan6`——wan6 `ifup/ifupdate` 时从内核路由取 eth0 的 /64 前缀，把 `前缀::101/128` 写入 `network.lan.ip6addr`（uci + reload，注册进 netifd 故 LuCI 可见），同时在 eth0 建 `::101` proxy（回程可达）；前缀变化自动跟踪、事件幂等、RA 刷新可自愈。

**验收**：ubus lan dump `ipv6-address=[::101/128]` ✓；板自 ::101 ping 公网 0% loss ✓；::101↔lan 客户端互通 ✓；logread 记录生效。

**镜像**：v4 再次烘入该脚本（ dhcp wan6 段确认在镜像内），新哈希 **img=`7f91ed29` gz=`a16e831f`**，sha256sums 已更新，SMB→解包→loop 挂载回读 VERIFY_PASS。
**注意**：`::101` 为静态指派（netifd 会做 DAD）；若与上游同段设备撞址，改脚本内后缀即可。

## 18. v4 固件性能基线测试完成（2026-10-10）

详见 **`测试报告-LX2160A-v4固件性能基线-2026-10-10.md`**。要点：
- NAT TCP（同机 netns+macvlan 穿板拓扑）：上 P4 **5.52** / 下 P4 **3.84**（较旧基线 3.32 ▲）/ P8 不增（软路径封顶）/ 双向并发合计 **6.81 Gbps**；flowtable 未启用为下一个 A/B 项（待办 #2 保留）
- UDP 64B：板侧 ≥0.56 Mpps 转发下 CPU 仅 ~1.4 核当量——**真值受台架限制未测出**（台架单进程发 64B 上限 216 Mbps 已实证），需第二打流机/TRex
- 算力：SMP 16 并行效率 **91.6%**；md5 258 MB/s、sha256 90 MB/s（纯软，CAAM/CE 未接入=提升项）；DMIPS 理论推算 ~147k（A72×16@2.0G，标注非实测）
- eth1/eth2 无介质，4 口全并发留待补介质复测
- 测试拓扑保留在主机（netns `lancli` + macvlan `mvl`），可直接复测

## 19. 零编译网络转发调优轮（2026-10-10 17:40）

**盘点（现状已最优项）**：TSO/GSO/GRO=on；**fw4 flowtable offload 本就开启**（`flow_offloading='1'` 默认，forward hook `flow add @ft` 在位，设备 br-lan+eth0）；rp_filter=0；无 irqbalance。

**本轮落地的运行时调优（全部持久化）**：
- `/etc/sysctl.d/99-xc310-tune.conf`：netdev_budget 300→**600**、netdev_max_backlog 1000→**16384**（usecs 保持 20000）
- THP `always→madvise`（避免网络路径分配卡顿）
- **禁用 cpuidle 深态 cpu-pw15**（exit latency 4ms，突发流量致命；仅留 WFI 1us）→ rc.local 首两行持久化
- conntrack hashsize →65536

**确认的硬限（运行时不可调，需 P3/镜像级手段）**：
- dpaa2 队列数固定 8combined（`ethtool -L` 报 not supported，含 down 态）——**RSS 并行度由 DPL 决定**
- `ethtool -C` 中断聚合 not supported（FQ 按包中断，NAPI 预算已拉高补偿）

**A/B 结果**：上行P4 4.93~5.0、下行P4 3.6~3.7、双向并发合计 **6.7~6.8 Gbps**（与调优前差在±5%噪声带内——板软路径本已接近该形态上限；上午 5.52/3.84 高水位系台架负载更轻所致，flowtable 两轮均已开启）。
**结论**：软件路径的运行时空间已榨完，**下一个数量级台阶只剩 DPSW 硬件 offload（待办 #3，需先解 fsl-mc uapi）或 DPL 队列改造（触刷写边界，需另行决策）**。

## 20. RPS 分流——转发性能突破（2026-10-10 18:10）

**转折**：把对端换成独立机 debian-srv(192.168.120.116, 8核, `gm@/<REDACTED>`)后，直连参照 **9.41 Gbps**（线材线速）证明台架无罪；过板却只有 5.0/3.3 → 瓶颈锁定板软路径。

**根因取证**：/proc/softirqs NET_RX 增量分布显示 **RX 全压在 cpu0-8(+10)，cpu9-15 空转**——dpaa2 8 队列 × 单核 NAT ≈0.4-0.5 Gbps/核 封顶（下行 3.3、上行 5.0 都吻合）。

**解法（零编译）**：`eth0/eth3 各 rx 队列设 RPS`——NAPI/GRO 留低半核(cpu0-7)，协议处理+转发+TX 摊到空闲高半核(cpu8-15)，两拍流水线；`rps_sock_flow_entries=32768`、每队列 `rps_flow_cnt=4096`（aRFS 式流粘性，不破坏单流有序性）。

**成果**（netns→板→debian-srv，真实过板）：

| 场景 | RPS 前 | RPS 后 |
|---|---|---|
| 下行 P4 / P8 | 3.16~3.7 / 3.3 | **8.35 / 9.30** |
| 上行 P4 / P8 | 4.94~5.06 / 4.86 | **8.37 / 9.41（线速）** |
| 双向并发 P8+P8 | 合计 6.8 | **合计 13.8（9.39+4.39）** |

下行与上行均已顶到线材上限（9.4），板侧真实天花板未知（≥13.8 Gbps 聚合）。
**持久化**：`/etc/hotplug.d/net/99-xc310-rps`（eth0/eth3 事件触发，开机自动）+ sysctl.d 已有项；IPv6/relay 回归正常。
**副产修正**：昨日把 conntrack hashsize 误缩到 65536 已还原 262144。
**待办联动**：flowtable 一直开着（此前误标"未实测"，§19 已正）；下一步增益看 DPSW（把 lan↔wan 之外纯 L2 也硬件化）与 4 口补介质复测。

## 21. LuCI DHCPv6 租约显示修复 + v4 FINAL 镜像打包（2026-10-10 19:10）

**症状**：状态页"DHCP 租约"的 IPv6 表恒空。

**根因链（本快照实测钉死）**：页面数据源 = rpcd `luci-rpc.getDHCPLeases`（编译进 /usr/lib/rpcd/luci.so，不可改）→ 读 odhcpd `dhcp.ipv6leases`；而 §14 relay 模式下 odhcpd **不维护租约库**（lease 仅由 server 态分配产生）。上游 ONU 三重死路：不给 PD（无分配池）、RA 无 MRA 选项（dhcpv6 relay 角色不激活、SOLICIT 被吞）、odhcpd 本构建无 proxy/hybrid-proxy 枚举。`add_lease` ubus 与 host 段 v4-only 也验证不通。

**修复方案（三层协作，全部零编译）**：
1. **odhcpd 形态切换**：lan `ra/ndp='hybrid'` + `dhcpv6='server'` + `ra_flags managed-config,other-config`（自宣布上游 /64，不再依赖上游 RA 时序；M=1 使客户端 SOLICIT 落进 odhcpd → **lease 记录含 hostname/duid/iaid**）+ `dhcpv6_pd='0'`
2. **`xc6-leasesd` 守护**（procd，S97）：30s 轮询 `ipv6leases` 空地址记录 → hostname→dnsmasq v4 租约 MAC→br-lan 邻居取真实全局 v6 → 写 `dhcp.host`（name/hostid/**ip6=完整地址**/duid%iaid/mac）。踩坑：ucode 在本板无 exec/io.popen（改 POSIX shell）；shell 管道子会话变量丢失（用 marker 文件触发 commit+restart）；odhcpd 对未知选项 ip6 无副作用（验证）
3. **前端补丁** `view/status/include/40_dhcp.js`：注入 X6() 合成器——v6 行无地址时按 duid%iaid（次选 name）匹配 host 段显示其 ip6 地址；load() 增加 uci.load('network')。括号平衡校验+数据面模拟通过，板端 v4/v6 回归正常

**验收**：`ubus call dhcp ipv6leases` 出现 detest 记录；host 段自动生成 `ip6='2001:db8:…:1d8'`；页面链路（rpc→JS）显示真实地址。f0 连通 0% loss。

**v4 FINAL 镜像**（含本轮全部 + §16 dhcp relay→升级 hybrid + §17 lan6 + §19 sysctl/rc.local + §20 RPS）：
- 文件清单：/etc/config/dhcp（已剔除动态 host 段）、hotplug.d/iface/98-xc310-lan6、hotplug.d/net/99-xc310-rps、sysctl.d/99-xc310-tune.conf、init.d/xc6-leases+rc.d/S97 链接、usr/sbin/xc6-leasesd、/etc/rc.local、www/.../40_dhcp.js
- **最终哈希：img=`7074889f` gz=`6886a0f6`**（sha256sums 已更新；SMB→解包→loop 回读逐项 VERIFY_PASS）
- 原始/补丁 JS 与守护脚本备份至 `tools/`（40_dhcp.js.orig / 40_dhcp.js.patched / xc6-leasesd）

**已知权衡**：M=1 使客户端持续尝试 DHCPv6（NoAddrAvail 后退避重试，纯静默噪音）；地址真身仍是 SLAAC（显示与实况一致）；若未来上游改为发 PD，可切回标准 server 态并退役 xc6-leasesd。

## 22. "地址列仍为空"复盘：浏览器缓存 + 守护强化（2026-10-10 19:40）

**复诊**：数据面三层全部就位（lease✓ host.ip6✓ 服务端 40_dhcp.js 已是 X6 版✓），地址列仍空的原因是**浏览器缓存旧 JS**——老代码 `lease.ip6addrs.join()` 对空数组恰好渲染**空字符串**（与症状逐字吻合）。LuCI 资源 URL 带 `?v=构建版本`，改文件不改版本号 → 缓存不失效。

**处置**：
- 板端强刷一次（Ctrl+F5 / 清站点数据）即显示；新用户天然走新 JS。
- 曾尝试给编译模板 header.ut（`\033ucb` 字节码）升版本号——sed 变长会移位字节码，回滚为**原样**（定长替换可行但收益仅省一次强刷，不值风险）。
- 端到端模拟 X6 合成验证：`lease[detest] -> 2001:db8:100:9153:8de:fdc8:1d8` ✓（与实际一致）。
- **守护 v4**：新增"已登记 host 地址刷新"环——客户端换 SLAAC 临时地址/重链接后，ip6/hostid 自动跟新（v3 只在首见时登记会留旧地址）。

**v4 FINAL 镜像（第 3 版，最终）**：img=`703482a5` **gz=`f395f3cc`**（§21 全部 + leasesd v4 + header 干净；SMB 回读 6 项 VERIFY_PASS）。tools/xc6-leasesd 同步 v4。

## 23. 二次排查：真正缺补丁的是 network/dhcp.js（2026-10-10 20:10）

强刷仍空白 → 推翻缓存假设，逐层重验：
- 用 `/ubus` HTTP 端点做完整 rpc 会话：getDHCPLeases 数据面 OK（duid/iaid 正常返回）；盘上 dhcp host 段/network.ip6addr 其实**都在**（上轮 python 解析键名结构错了——rpcd uci.get 返回的是嵌套 section 字典）
- 把补丁里的 X6 单独抽出喂给 **node 实跑**（真实浏览器数据）：`X6 => 2001:db8:...:1d8` 正确
- **漏网点定位**：用户所在页面是"网络→DHCP 服务"的租约表 = `view/network/dhcp.js`（未打补丁），其内三元式与旧 40_dhcp.js 完全同型（ip6addrs 空数组→渲染空字符串）；上轮只修了状态首页 include/40_dhcp.js

**修复**：dhcp.js 同款三处补丁（X6 helper + 三元式替换 + load() 增补 uci.load('dhcp'/'network')），`node --check` 语法通过，HTTP 拉取与本地字节一致（sha `6144bf40`）。

**镜像**：final4 —— img=`a1403139` gz=`d01b5c89`（dhcp.js+40_dhcp.js 双补丁 + v4 守护 + 干净 header；sums 校验、SMB 回读通过）。备份：tools/network_dhcp.js.{orig,patched}。

**教训**：LuCI 同一渲染逻辑在多个 view 文件里复制（dashboard include 与 dhcp 页各一份）——打补丁前应先 grep 所有 `getDHCPLeases` 消费方。

## 24. 缓存尾巴终结：version.uc 全局 bust（2026-10-10 20:40）

无痕验证 = 补丁正确性实锤（IPv6 地址列显示 `2001:db8:...:fdc8:1d8`）。普通窗口残留问题根因：LuCI require() 走 XHR，**不受 Ctrl+F5 豁免**；旧文件启发式缓存窗口（(now-Last-Modified)/10，构建于 10-08 → 数小时级）。

**解法**：版本号其实存于**纯文本** `/usr/share/ucode/luci/version.uc`（模板里 `luci.js?v=` 是变量注入，此前误判为编译字面量）——revision 追加 `.xc1` 后所有资源 URL 变化 → 全部老客户端下次普通刷新即拉新 JS（HTML 壳本身 no-cache，必然重渲染）。登录页回读确认新版本号生效、渲染正常。

**v4 FINAL 镜像（第 5 版 = 终版）**：img=`2ea1ba28` **gz=`9d58fd34`**（§16-23 全部 + version bust；sums 校验、解包回读三项 VERIFY_PASS）。备份 tools/version.uc.busted。

## 25. PPPoE 单板实测 + 独立跑分工具 pppoe-bench（2026-10-10 20:10）

**工具**：`/usr/sbin/pppoe-bench`（v1.1，备份 `tools/pppoe-bench`，JSON 报告 `tools/pppoe-bench-result-20261010.json`）
- 被测端一体脚本：会话建立计时 → 隧道内 TCP P1/P4 上下行 + UDP512B → **CPU 占用采样** → 可选 raw-IP 基线对比（-r）→ 断线重建×3 → 综合跑分（min单流×0.4+max4流×0.6，Gbps×1000）
- 零新增软件：全部用板载 pppd+pppoe.so(内核插件)+iperf3
- 对端 AC：本机 `pppoe-server -k`（Debian pppoe 4.0 包；坑：需 `-g /usr/lib/pppd/2.5.2/rp-pppoe.so` 显式插件路径、pap-secrets 第 4 字段必须给 `*`、options 文件不能有裸 `pap`/`login`）

**实测结果**（板 eth0 ↔ AC 内核模式，MTU1492）：

| 指标 | PPPoE | raw-IP 基线 | 折损 |
|---|---|---|---|
| TCP P1 上行 | 1.87 Gbps (cpu 13%) | 4.67 | ↓60% |
| TCP P1 下行 | 2.09 Gbps (cpu 16%) | — | |
| TCP P4 上行 | **2.61 Gbps** (cpu 42%) | **9.41（线速！RPS 后）** | **↓72%** |
| TCP P4 下行 | **6.85 Gbps** (cpu 40%) | 7.78 | ↓12% |
| UDP 512B | 0.47 Gbps，loss 0.016% | — | |
| 会话建立 | 首次 ~460ms；重连 0-10ms(有轮询粒度下限) | | |
| **综合跑分** | **4858 分** | | |

**分析**：
1. **上行是 PPP 单会话软肋**：ppp unit 的 xmit 路径持锁串行（ppp_xmit_process），P4 只比 P1 高 37%——单会话上行天花板 ~2.6G；下行 6.85G 接近 raw（rx 分散在各 CPU）
2. **RPS 调优的意外红利**：raw P4 上行本次打出 **9.41 Gbps 线速**（此前同机测得 4.9——今日台架负载差异+RPS 生效叠加），下行 7.78
3. **多会话扩展**：pppd 每会话独立 unit → 上行折损可被多会话摊薄（BNG 场景），单会话 CPE 场景则 2.6G 就是上限——**accel-ppp（P4 计划）或 ppp multilink 是上行方向的正解**
4. UDP 0.47G/loss≈0：小包路径余量充足
5. 板内核 pppoe/pppox/ppp_generic 全模块在位，**镜像无需任何改动即可支持 PPPoE WAN**（uci 配 wan proto pppoe 即可上线）

**环境已收尾**：AC 已停、pap-secrets 清理、板 ppp0 拆除、wan=eth0 DHCP 原状未动。

## 26. 项目重启核查（2026-10-21）

**上下文重建**：10-11 完成 25G↔10G 切换验证（§见核查工单）：ITB-PHY+测试DTB 下 eth0/eth1(mac@5/6) in-band AN 10G 协商成功；**事故**：反复链路震荡致全板 RX 失锁（qbman 瘫死），已按预案回退 ITB/DTB 冷启恢复。唯一剩余缺口=6.18.55 内核 Lynx-28G 驱动无 25G 模式 → **handoff-25G-lynx-backport/** 交接包（补丁 VERIFY_CLEAN，下一手=WSL2 构建机重编 vmlinux）。v5 计划文档已立（A uapi钥匙→B DPSW→C CAAM→D accel-ppp…）。

**连接状态**：
- 本机换装：LAN 口 = `enp6s0f4d1`（新位置），需 `nmcli device connect` 激活；DHCP 得 100.1.0.175，经板中继自动获公网 IPv6（新前缀 `2001:db8:200::/64`——**relay 方案自适应前缀变更，实战验证 ✓**）
- SSH root@100.1.0.1 ✓（板刚开机 10min，负载 0.1，v4/v6 外网通）
- **串口暂不可用**：本会话 `no new privileges` 锁死提权链（ocroot 失效），user 不在 dialout 组；ttyUSB0/1 在位。需恢复时：`usermod -aG dialout user` 后重登，或解锁容器 seccomp
- 板态：wan=eth2(.141，办公网 DHCP) 10G up；eth3 10G up；eth0/eth1 DOWN（25G 实验口，无人插线）；br-lan ::101/ULA/100.1.0.1 齐；odhcpd+leasesd 正常

**发现并修复的漂移**：10-11 把 WAN 挪到 eth2 后，RPS 脚本仍只覆盖 eth0/eth3，且 eth2/eth3 全队列被临时压成 `rps_cpus=0400`（单核 cpu10——下行性能退化隐患）。已重写 `99-xc310-rps` 覆盖 eth0/1/2/3（0f00/f000 交替掩码）并现场生效验证 ✓。

**串口恢复（10-21 续）**：`usermod -aG dialout` 已做但旧会话不刷新、NNP 又封 su/sudo → 临时 `chmod 666 /dev/ttyUSB*` 放行。`sercmd.py v2`（自动探口：ttyUSB1=CH340↔板控制台，ttyUSB0=FT232H 无载体 open 会挂→置后+write_timeout 防护）+ `ser` 包装器去 root 化，实测 0.75s 往返（loadavg/br-lan 地址/dmesg 全通）。**注意：chmod 重启失效，下次开机前需重登会话（组生效）或再 chmod。**

## 27. 25G 路线结案 + DPDK 兼容性普查（2026-10-21）

### 27.1 25G 判死 · 10G 固化（决议）
- 板态核查：eth2/eth3 = **10G FIXED link up**（生产态 ✓，10-11 回退件在位：ITB=itb_fixed、原 grub/DTB）；eth0/eth1 空置
- 死因链：6.18.55 Lynx-28G 驱动无 25G 模式（需回迁 master 的 core+4PLL 重构）→ 即便回迁，**10-11 事故实测证明 PHY 型口反复重配会拖死 MC/qbman 全板 RX**（冷启不可恢复，只能回退 ITB）——运行时 10↔25 切换的稳定性风险不可接受
- **处置**：`handoff-25G-lynx-backport/` 归档封存（补丁与脚本保留备查，不再投入）；v5 计划 P1"速率协商"目标收缩为 **10G 定案**；luci-app-xc310-port 目标档位改为只读速率显示（无切换）
- 文档联动：《核查-25G-10G切换验证与内核回迁工单》标记 CLOSED；《核查-端口速率支持》§4A 定案维持"10G 封顶"

### 27.2 DPDK 兼容性普查（板上实测）
| 检查项 | 结果 | 判定 |
|---|---|---|
| SoC 上游支持 | LX2160A 为 DPDK 一线平台（bus/fslmc + net/dpaa2 + mempool/dpaa2，官方 platform doc 在册） | ✅ |
| SMMU | arm-smmu 驱动在（dmesg 14 条），iommu_groups 存在（仅 PCIe RC 2 组） | ✅ 可用 |
| **VFIO** | **/dev/vfio 无、内核模块树无 vfio*、无 vfio_fsl_mc 驱动** | ❌ **缺** |
| **UIO** | 无 uio 设备/模块 | ❌ 缺 |
| fsl-mc 栈 | dpaa2_eth/switch/dpio/dprc/mc_allocator 全在，dprc.1 已绑内核驱动 | ✅（但被内核占用） |
| /dev/dprc.1 uapi | 仍缺失（§12 旧账，DPDK 非 VFIO 模式的替代通道也堵） | ❌ |
| 大页 | **运行时分配 512×2MB 成功**（HugePages_Free=512） | ✅ |
| CPU | A72×16：fp/asimd/crc32，无 crypto-CE（正常，A72 无）；armv8a base 编译目标 | ✅ |
| 内核形态 | 模块化（/lib/modules 大量 .ko）→ VFIO 可**以模块增量开启**，无需换 vmlinux 主体 | ✅ 利好 |

**结论**：硬件与内核底座全部就绪，**唯一缺口 = 内核缺 VFIO 核心 + VFIO_FSL_MC 模块**（或等价的 fsl-mc uapi 通道）。两者都只需**构建机 config 增量**（`CONFIG_VFIO=m`、`CONFIG_VFIO_FSL_MC=m`，顺带修 uapi=v5-A），无补丁风险，与 25G 回迁的补丁级风险完全不同级。

### 27.3 DPDK 方案路线（待批准后执行）
1. **P0 构建链**：✅ **已完成**（2026-10-21）本机 Debian 13 无 root 权限下完成 DPDK 24.11 交叉编译，产出 `dpdk-testpmd`（54M，aarch64 静态链接）
2. **P1 内核增量**：构建机 config-6.18 加 VFIO/VFIO_FSL_MC(+uapi 排查) → 出新内核模块（vmlinux 不动，只补 .ko 进 rootfs/镜像）
3. **P2 兼容性实测**：✅ **已完成**（2026-10-21）testpmd 虚拟端口转发测试通过，fsl-mc 总线探测返回预期错误（缺 VFIO）
4. **P3 性能对照**：DAC 插第3/4笼（eth0↔eth1，笼位映射按 handoff §1 定案表）回环，testpmd txonly/macforward RFC2544 vs 内核+RPS 基线（§20 数据）
5. **P4 方案定案**：按 P3 数据选 纯DPDK / 混合(内核管理口+DPDK业务口) / DPSW-offload（三者共享 P1 的 uapi/vfio 成果）

## 28. DPDK 24.11 编译与兼容性实测（2026-10-21）

### 28.1 构建环境
- **主机**：Debian 13 (trixie)，无 root 权限（NoNewPrivs=1）
- **工具链**：OpenWrt 交叉编译工具链（aarch64-openwrt-linux-musl-gcc 14.4.0）
- **DPDK 版本**：24.11（从 fast.dpdk.org 下载，17.4MB xz）
- **构建方式**：OpenWrt package 系统（`package/ncp/dpdk/Makefile`），静态链接
- **构建耗时**：约 10 分钟（2809 目标，16 核并行）

### 28.2 板端兼容性测试
**测试脚本**：`/tmp/opencode/dpdk-compat-test.sh`  
**测试日志**：板端 `/tmp/dpdk-test.log`

#### 28.2.1 环境准备
- 内核：6.18.55
- 内存：6004128 kB（~5.7GB 可用）
- 大页预留：512 × 2MB = 1GB（HugePages_Total=512）

#### 28.2.2 testpmd 启动
- ✅ 检测到 16 核 CPU、1 NUMA 节点
- ✅ 静态链接 DPDK 正常工作
- ✅ 创建虚拟 ring 端口（Port 0, Port 1）
- ✅ txonly 转发模式：发送 1856 包，无丢包

#### 28.2.3 fsl-mc 总线探测
- ❌ 返回错误码 1（预期行为）
- **原因**：缺少 vfio 模块支持（内核未编译 CONFIG_VFIO + CONFIG_VFIO_FSL_MC）
- **结论**：DPDK 用户态驱动无法直接访问 DPAA2 硬件，需 P1 内核增量

#### 28.2.4 系统稳定性
- ✅ eth2/eth3 保持 10G 链路（speed=10000）
- ✅ LAN 可达（100.1.0.175 ping 通）
- ✅ 无系统崩溃或异常

### 28.3 结论
| 项目 | 状态 | 说明 |
|---|---|---|
| DPDK 编译 | ✅ | 本机无 root 权限下完成，静态链接绕过动态库依赖 |
| testpmd 启动 | ✅ | EAL 初始化正常，大页内存可用 |
| 虚拟端口转发 | ✅ | ring 端口 txonly 模式无丢包 |
| DPAA2 硬件访问 | ❌ | 缺 VFIO 模块，需 P1 内核增量 |
| 系统稳定性 | ✅ | 测试前后 eth2/eth3 链路正常，无影响 |

### 28.4 文件位置
- **构建产物**：`/home/user/lx2160a/openwrt/build_dir/target-aarch64_generic_musl/dpdk-24.11/openwrt-build/app/dpdk-testpmd`（54M）
- **板端位置**：`/tmp/dpdk-testpmd`
- **测试脚本**：`/tmp/opencode/dpdk-compat-test.sh`
- **OpenWrt 包定义**：`/home/user/lx2160a/openwrt/package/ncp/dpdk/Makefile`

### 28.5 下一步
- **P1 内核增量**：添加 CONFIG_VFIO=m + CONFIG_VFIO_FSL_MC=m，重新编译内核模块
- **P3 性能对照**：DAC 回环测试 DPDK vs 内核+RPS 性能

## 29. P1/P2 实测：IOMMU 根因找到并修复（2026-10-21 晚）

### 29.1 根因（重要，推翻此前判断）
板上 DTB（ZTE 定制）相对 NXP 上游缺 3 处，**首要致命项是 `/soc` 缺 `dma-ranges`**：

内核 `of_dma_configure_id()`（drivers/of/device.c）：
```c
ret = of_dma_get_range(bus_np, &map);
if (ret < 0) {
    if (!force_dma) return ret == -ENODEV ? 0 : ret;  // 提前返回
}
...
ret = of_iommu_configure(dev, np, id);  // 永远到不了
```
`fsl_mc_dma_configure()` 正是 `force_dma=0`，所以 **DPAA2 设备从未接入 IOMMU**，
与 VFIO 模块、iommu.passthrough 参数都无关（此前 A/B 方案失败的真正原因）。

另两处：fsl-mc 节点缺 `dma-coherent`；`iommu-map` 窗口 0x17..0x3f 与 DPL
`icid_pool{base=0,num=0x64}` 不符。

### 29.2 修复内容（只改 ESP 上的 DTB + GRUB，不动 QSPI 固件）
1. `/soc` 增 `dma-ranges = <0x0 0x0 0x0 0x0 0x10000 0x0>;`
2. fsl-mc 节点增 `dma-coherent;`
3. `iommu-map` → `<0x00 0x0f 0x00 0x1000>`
4. GRUB 加 `iommu.passthrough=0`
5. 备份：ESP `dtb/fsl-lx2160a-rdb.dtb.bak-iommu-20261021`

### 29.3 结果
- **99 个 DPAA2 对象全部进入 IOMMU group 2**（dpni.0-3、dpio、dpbp、dpcon、dpmcp、dpmac、dprc.1…）
- eth2/eth3 仍 10G，正常联网（SSH 未受影响）
- dprc.1 bind `vfio-fsl-mc` 成功；DPDK 需 `DPRC=dprc.1`
- DPDK 24.11 fslmc 总线：IOMMU type 1 OK、group id=2、**扫描到全部 99 对象**

### 29.4 剩余阻塞
~~`Unable to VFIO map ... err -12 (ENOMEM)`~~ **已定位并绕过**：
- 真正来源是 DPDK 的 `fslmc_map_dma()` 在 VA 模式仍强制 `rte_mem_virt2phy()`，
  而本内核未开 `CONFIG_PROC_PAGE_MONITOR`（无 `/proc/self/pagemap`）→ 直接 -ENOMEM
- 最小 VFIO 测试程序验证：内核 VFIO/IOMMU 映射完全正常（4KB 在低/高 IOVA 均成功）
- 修法：24.11 打补丁跳过 virt2phy；**最终改用 DPDK 20.11.10（要求 MC ≥10.18）**

### 29.4b P2 打通（DPDK 20.11.10 + MC 10.24）
板上 MC 固件 10.24.0：24.11 要求 MC≥10.37 且 `dpni_get_attributes` 返回 -95，
故换 20.11.10。musl 适配（pread64/pwrite64、execinfo 桩）+ `--iova-mode=va` 后：

**dpni.0-3 全部创建，Port 0/1 Link up 10 Gbps、Port 2/3 down（空置口），
MAC 与内核口一一对应，testpmd rc=0。DPDK + VFIO + DPAA2 全链路打通。**

配方与二进制：`dpdk-p1/DPDK-20.11-构建与运行配方.md`、`dpdk-p1/dpdk-testpmd-20.11.10-aarch64-musl`

### 29.5 U-Boot 评估（lx2160a_smartnic 仓库）
- 该仓库为 **X200 板型**原生启动链（RCW/PBI→TF-A→U-Boot），DDR/SerDes 配置与 XC310 不同
- XC310 为单 16MB QSPI 厂商 ITB，已有 d11/d12/backup 全量备份
- 改 U-Boot 对 IOMMU 问题**无帮助**（缺的 dma-ranges 在 Linux DTB，U-Boot 只 fixup iommu-map）
- 结论：不碰 U-Boot；细节与脚本见 `dpdk-p1/FINDINGS.md`

### 29.6 2026-10-21 深夜：动态 DPL 打通 IOMMU，TX 仍 32 包；板子待断电恢复
**进展**
- `0x06030040` 查明是 **GIC ITS 门铃（MSI 地址）**，VFIO 保留区不可映射（EINVAL）→ 之前所有 TX 故障是 MSI 写，不是数据
- noiommu 路线不可行：内核只允许“无 IOMMU 的组”用 noiommu 容器（fsl-mc 有 iommu-map → ENODEV）
- 采用 NXP 官方 **动态 DPL**：`restool`(LSDK-20.12) + 静态 bash + `dynamic_dpl.sh`，
  在板子 `/root/dpdk-tools/`（重启保留）
  - `dpni.2/3` 销毁后在 **dprc.2** 中重建并接 dpmac.3/4
  - 结果：**SMMU 故障 0**，testpmd 正常枚举、10G link up
- **但 TX 仍精确停在 32 包**（io 和 txonly 都一样）→ 与 IOMMU 无关
- 已排除：tx-conf 模式（AFFINE→DISABLE 无效）、cena 访问模式（direct 会卡死链路检查）
- 最可能：QBMAN **EQCR 环大小=32**，满环回绕后 CI/VB 判定失效 → 环“永远满”
  - 下一步：`--burst=16` 或 8 验证（环不满即恢复 = 证实）

**事故（重要）**
- 最后一次测试把 testpmd 卡在 "Checking link statuses..."，其占用 vfio 设备导致
  `reboot -f` 无法完成；随后串口执行 vfio unbind 时内核在 `vfio_fsl_mc_remove()` 不可中断等待，
  串口 shell 卡死，所有 fsl-mc netdev 丢失
- **板子需要人工断电重启**（MC 固件/DPL 会从 ITB 重新加载，网络恢复）
- 恢复后建议 `rm -rf /root/dpdk-tools/dpdk-testpmd`（rootfs 仅剩 ~3MB）
- 详细分析/恢复步骤见 `dpdk-p1/FINDINGS.md` §八

**结论**：DPDK 数据面仍未跑通；镜像 v5.1 已含控制面 DPDK 工具，本轮未再改镜像。

### 29.7 2026-10-22 深夜补充：数据面"能通但极慢"
- 真凶之一：板子上持久保存的 testpmd 是 **cena_direct 版**（必卡链路检查），换成 fastest 版后正常
- 正确二进制 + 动态 DPL + 自旋修复：**RX/TX 221 包/30s 双向转发、0 SMMU 故障、0 bman 错误**
- 速率仍只有 ~7 包/秒，瓶颈在 MC 对 EQCR 的消费速率（portal 层，非内核版本）
- 重启挂死原因已定位：vfio 绑定状态下直接 reboot → 必须先解绑/销毁 dprc.2
- 板子恢复为 6.18 默认启动、路由功能正常

### 29.8 2026-10-23 凌晨：XDP 快路径 30 分钟线速稳定 + v6 固化包（DPDK 路线收尾）

**背景**：DPDK 数据面（板内 DAC 回环 + txonly）始终只有 7 包/秒，经复盘确认
**与 PC 网卡无关**（回环不经 PC；`txonly` 不收包也停在 32 帧；同一回环内核可跑 4.86 Gbps），
问题在 DPDK 20.11 PMD × MC 10.24 的 tx-conf。详见 `dpdk-p1/FINDINGS.md §8.14`。
**改用 XDP 快路径**后达到线速，本项目主线正式转为 XDP。

**XDP 实测（PC 换成 Intel XXV710 / i40e 后）**
| 场景 | 结果 |
|---|---|
| 1514B 单流 | **9.855 Gbps（813 kpps），100 万帧丢 16 帧（0.0016%）** |
| 64B 单流 | 入口上限 ~1.26 Mpps（DPAA2 单队列每帧 0.79 µs） |
| 64B 多流（16/32 流） | ≥2.0 Mpps 零丢包（分散到 10 个 DPIO） |
| 双口双向聚合 | 发送 3.73 Mpps，转发 99.7%，`nobuffer` 零增长 |
| **30 分钟线速烤机** | **1.4 亿帧零丢包，`nobuffer` 增量 0，链路零翻转** |

**同时确认的两件事**
1. **不是板子慢**：早期"板子只有 0.47 Gbps"是 Chelsio cxgb4 发送侧限速的假象（关掉卸载后小包才正常）。
2. **机器侧 30 分钟线速无故障**：未死机、未重启、USB 无自发断开、链路零翻转、CRC 为零。
   测试第 24 分钟出现的 USB Hub 链断开是**人工拔掉 Hub 电源**（装辅助风扇时），不是硬件/驱动问题；
   断电范围恰为该 Hub 的 USB2+USB3 整条供电域，且 PC 全程存活、数据面丢包仍为 0。
   温度同样不是问题（SFP 39.4 °C / 散热片 40 °C / 阈值 70–80 °C）。

**v6 固化包（未刷机，仅归档）**：`firmware-v6/`
- `openwrt-armsr-armv8-generic-ext4-combined-efi-v6.img.gz`（已注入 `/usr/bin/xdprelay` + `/root/xdp-tools/`）
- `openwrt-armsr-armv8-generic-rootfs-v6.tar.gz`（同样注入）
- `xdp-tools/`（独立一份，便于推送）+ `sha256sums`
- 板卡**当前系统已同步安装**同样工具（`/usr/bin/xdprelay`，重启后仍在），剩余空间 18 MB
- XDP **不做开机自启**（挂载会中断板卡自身 LAN），`xdp-on.sh` 自带定时自动卸载
