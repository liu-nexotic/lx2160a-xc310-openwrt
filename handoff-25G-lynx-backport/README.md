# 25G↔10G 内核回迁 · 交接包（handoff）

> 项目性质：中兴 ZTE Neo XC310 云计算卡（NXP LX2160A）再开发，非营利个人研究用途。
> 生成：2026-10-11 ｜ 上一手：detest 工作站（Linux）经串口+SSH 实机验证 ｜ 下一手：**WSL2 构建机**（出内核）
> 配套：`核查-XC310-25G-10G切换验证与内核回迁工单-2026-10-11.md`（证据链、事故复盘 §5A、笼位映射 §5B）

---

## 0. 一句话交接

25G↔10G 运行时切换的**唯一剩余缺口 = 板载 6.18.55 内核的 Lynx-28G PHY 驱动没有 25G 模式**（ITB/DTB/phylink/dpaa2-mac 全链路已实机打通并验证）。本包提供**已验证可干净应用**的回迁补丁 + 板端全部工件 + 操作脚本。**构建机只需做一件事：把补丁打进内核重编，出 vmlinux。**

## 1. 当前板子状态（重要，别踩）

- **已回退到生产安全态**：ITB=FIXED XFI 全口、grub 原双入口、原 DTB；eth0(WAN)/eth2/eth3 实测 link 正常；
- 运行态网络：`wan=eth2`（办公网，DHCP 192.168.120.128，外网通）、`lan=br-lan(eth3)` 100.1.0.1；
- 板端已存在：`/root/mtdwr`、`/root/itb_phy.dtb`(旧v1,AN-on)、`/root/backup-20261011/`（原 grub.cfg + 原 DTB）；
- ESP 上已存在测试 DTB：`/efi/openwrt/dtb/fsl-lx2160a-rdb-25gtest.dtb`（本包 board/ 有同名件，MD5 一致即可复用）。

### 凭据
| 项 | 值 |
|---|---|
| 板 root 口令 | `<REDACTED>` |
| LAN SSH | `root@100.1.0.1`（dropbear，无 sftp，用 sshpass） |
| 串口 | `/dev/ttyUSB1` 115200（`ser '命令'` 包装，见 scripts/serial-transfer.md） |

### 笼位映射（实测定案，面板编号不可信）
| 物理笼（自 PCIe 挡板数） | eth | dpmac | 属性 |
|---|---|---|---|
| 第1口（近PCIe） | eth3 | mac@4 | FIXED 10G |
| 第2口 | eth2 | mac@3 | FIXED 10G |
| **第3口** | **eth0/eth1** | mac@5/6 | **★25G 候选组（切换口）** |
| **第4口** | **eth1/eth0** | mac@6/5 | **★25G 候选组（切换口）** |

> 第3/4口 = eth0/eth1（mac@5/6，lanes E/F）= 25G 切换实验的唯一正确位置，DAC 直连这两口。

## 2. 本包内容

```
handoff-25G-lynx-backport/
├── README.md                          ← 本文件
├── patches/
│   ├── 0001-phy-fsl-lynx-import-core-refactor.patch   内核：引入 master lynx core+28g，加 25G 模式
│   └── 0002-net-pcs-lynx-add-25gbaser.patch           pcs-lynx：加 PHY_INTERFACE_MODE_25GBASER 分支
├── src/
│   ├── master/   上游 torvalds/master 原始 4 文件（对照用）
│   └── v6.18/    gregkh/linux-6.18.y 原始 4 文件（补丁基线）
├── board/
│   ├── itb_phy2.dts/.dtb     ITB v2：mac@5/6 = PHY型 + AN OFF（修正 v1 事故诱因）
│   ├── xc310-25gtest.dts/.dtb 测试 DTB：dpmac@5/6 in-band-status + serdes lane + pcs-handle
│   ├── itb_fixed_rollback.dtb 回退件（=当前生产 ITB）
│   └── grub.cfg.testentries     三入口 grub（25gtest / orig / failsafe）
└── scripts/
    ├── deploy-itb-phy2.sh     板端部署 ITB v2 + 校验（之后必冷启动）
    ├── rollback-itb.sh        板端一键回退 ITB（玩挂时救命）
    ├── test-25g-matrix.sh     板端 25G↔10G 验收矩阵（含 50 次反复 + 强制纪律 pause）
    └── serial-transfer.md     串口传文件方法（printf 八进制法，已实战）
```

补丁已用 `patch -p1 --dry-run` 对 gregkh/linux-6.18.y 的对应文件验证：**两包均 VERIFY_CLEAN**。

## 3. 下一手（构建机）要做的事

### 3.1 应用补丁 + 重编内核
构建环境：WSL2 Ubuntu + OpenWrt snapshot（r0-76144d6，kernel 6.18.55）。补丁放 `target/linux/armsr/patches-6.18/`（注意：写**子目标** config，非 target 级——历史坑）。

```bash
# 校验补丁基线一致（可选但推荐）
cd <openwrt>/build_dir/.../linux-6.18.55   # 或 prepare 后的内核树
patch -p1 --dry-run < 0001-phy-fsl-lynx-import-core-refactor.patch
patch -p1 --dry-run < 0002-net-pcs-lynx-add-25gbaser.patch
# 若 dry-run 有 fuzz：以 src/v6.18/ 为基线手工对齐（6.18.55 vs 6.18.y-tip 可能微差）

# 应用后确保配置项开启（target/linux/armsr/armv8/config-6.18）
CONFIG_PHY_FSL_LYNX_28G=y
CONFIG_PCS_LYNX=y
CONFIG_DPAA2_MAC=y            # 6.18 已内联进 dpaa2-eth，确认在

make target/linux/compile     # 走官方链！勿手工 objcopy（会毁 EFI stub）
```

产物 vmlinux（PE/COFF 带 EFI stub）替换 ESP 的 `/efi/openwrt/vmlinux`。

### 3.2 补丁做了什么（供 review）
- **0001**：把上游 master 的 `phy-fsl-lynx-core.{c,h}` + 重构版 `phy-fsl-lynx-28g.c` 引入 6.18，新增公共头 `include/soc/fsl/phy-fsl-lynx.h`，更新 Kconfig/Makefile。核心增益：`lynx_28g_pll_read_configuration` 现识别 `FRATE_12G_25GVCO → 25GBASE-R`；`set_mode` 新增 `LANE_MODE_25GBASER` 分支（change_proto_conf + remap_pll + EQ）；`lx2160a_serdes1_lane_supports_mode`：25G 仅 lane2/3 不可用（**E/F=lane4/5 可用**）。
  - 已做适配：6.18 的 `EXPORT_SYMBOL_NS_GPL`/`MODULE_IMPORT_NS` 宏要求**裸标识符**命名空间，补丁里已把 master 的 `"PHY_FSL_LYNX"` 字符串字面量降级为 `PHY_FSL_LYNX`（否则编译不过）。
- **0002**：`lynx_pcs_config` 的 switch 加 `case PHY_INTERFACE_MODE_25GBASER:`（与 10GBASE-R 同为无 AN 透传）。

### 3.3 备选方案（若整体重构编译受阻）
退化为**最小补丁**（只改 6.18 现有 `phy-fsl-lynx-28g.c`，不引入 core）：
1. `#define LYNX_28G_PLLnCR1_FRATE_12G_25GVCO 0x16000000`；
2. `lynx_28g_pll_read_configuration` 加 `case ...12G_25GVCO: __set_bit(PHY_INTERFACE_MODE_25GBASER, pll->supported);`；
3. 仿 `lynx_28g_lane_set_10gbaser` 写 `lynx_28g_lane_set_25gbaser`（`PROTO_SEL_25G=0xd0`、`IF_WIDTH_20_BIT`、PCCD 使能位 `E25G_CFG(id)=28-id*4`、`N_RATE_DOUBLE`、EQ 值参照 master src/master/ 对应函数）；
4. `set_mode` switch 加 25GBASER 分支。
> 注意 6.18 是 2-PLL 简化模型，lane E/F 实际接 PLL2/3——最小补丁可能读错 PLL，**优先用 0001 整体重构版**。

## 4. 上板实验流程（内核就绪后）

```
1. 备份现网：确认 /root/backup-20261011/ 完整；串口在线
2. 换内核：拆盘 loop 挂 ESP → 替换 vmlinux + 放 grub.cfg.testentries（默认走 25gtest DTB）→ 装回
3. 部署 ITB v2：串口传 board/itb_phy2.dtb → sh deploy-itb-phy2.sh → 【断电冷启动】
4. DAC 连第3口↔第4口（eth0↔eth1）
5. sh test-25g-matrix.sh  ← 严格按 pause 提示，一次一口，间隔≥10s
6. 任一步异常 → rollback-itb.sh + 冷启动，回到生产态
```

## 5. 验收判据
- `ethtool eth0` Supported 出现 `25000baseCR/SR/LR/ER` → 回迁成功 + 硬件 25G 网存在；
- 双 25G DAC 直连 `Link is Up - 25Gbps` → **25G 运行时切换成立**；
- 50 次 10↔25 反复切换无卡死、carrier 每次正确 → 稳定性达标；
- 若 Supported 仍只有 10G → 定案：该 lane PLL 无 25G 网，25G 需改 RCW（固件域，超出项目边界），如实上报。

## 6. 血泪纪律（10-11 事故复盘，必读）
1. **AN 必须 off**（本包 itb_phy2 已改）——v1 用 AN-on，DAC/交换机对端不做 CL73 AN，制造不稳定重试循环；
2. **一次只 bounce 一个 PHY 型口，间隔≥10s**——反复 lane 重配会把 MC/qbman 状态机拖死（当时四口 RX 集体失锁、BPID 全 no-response）；
3. **MC 是独立子系统，软重启不重置**——出问题必须【断电冷启动】，别 reboot；
4. **判据只认板端 carrier**——主机侧 QLogic 对无源 DAC 常报假 link（carrier=1 但无流量）；
5. 内核回迁完成前，**不要再上板做 25G 切换**（6.18 驱动无 25G，纯风险）。

## 7. 参考
- 姊妹板 Rhinelab X200 SmartNIC 开源 BSP（同 SoC、同 CPLD、RCW S1=18 native18 双速率实测过）：`github.com/lenxy-ea/lx2160a_smartnic`（`hardware-evidence-v1.json`、`dual-rate/manual-rate/`、`profiles/.../dpl`）。
- 上游 phy-fsl-lynx 25G 能力：torvalds/linux master `drivers/phy/freescale/phy-fsl-lynx-{28g,core}.c`。
