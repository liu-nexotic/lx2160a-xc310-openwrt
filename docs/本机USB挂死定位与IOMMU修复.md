# 本机（detest）USB 全挂故障定位与修复

日期：2026-10-22
主机：MSI B760M GAMING PLUS WIFI DDR4 (MS-7D99)，内核 6.12.111+deb13-amd64

## 1. 现象

- 22:04、22:11 两次，19 个 USB 设备（含串口 CH340 /dev/ttyUSB0、Hub、键鼠）
  在 1 秒内全部消失，xHCI 不再响应，只能物理重启。
- 两次都发生在 PC 侧对板卡打流（Chelsio T6225，raw socket + promisc）期间。

## 2. 根因（journalctl -b -1 / -b -2 -k）

失败链完全相同：

```
xhci_hcd 0000:00:14.0: ERROR Transfer event TRB DMA ptr not part of current TD ep_index 5 comp_code 36
xhci_hcd 0000:00:14.0: ERROR unknown event type 37
xhci_hcd 0000:00:14.0: Frame ID ... beyond range
xhci_hcd 0000:00:14.0: WARNING: Host System Error
xhci_hcd 0000:00:14.0: Abort failed to stop command ring: -110
xhci_hcd 0000:00:14.0: xHCI host controller not responding, assume dead
xhci_hcd 0000:00:14.0: HC died; cleaning up
```

结论：

- **不是下游 Hub 的问题**。所有 Hub（GenesysLogic 4 口 ×4、USB3.2 Hub 等）
  每次启动均正常枚举，无 over-current、无 cannot enable port、无 descriptor 读失败，
  挂死前也没有任何 Hub/USB 设备事件。
- 是 **xHCI 事件环内存被破坏**（事件类型是垃圾值、TRB 指针不属于任何 TD）→ Host System Error → HC dead。
- 触发条件：`cxgb4 enp6s0f4: entered promiscuous mode`（Chelsio 开始大量收发）后 **1 秒内**必然开始报错。
- 放大因素：内核参数里有 **`intel_iommu=off`**（`DMAR: IOMMU disabled`），设备 DMA 完全无隔离，
  某个设备（Chelsio 高负载下）的异常 DMA 可直接踩坏 xHCI 的 ring 内存。

## 3. 修复

`/etc/default/grub` 中去掉 ` intel_iommu=off`，`update-grub` 后重启。
重启后：`DMAR-IR: Enabled IRQ remapping in x2apic mode`，`iommu: Default domain type: Translated`，
21 个 IOMMU 组。

### 验证（修复后连续 4 次打流，含之前必挂的 promisc 场景）

| 测试 | 流量 | 结果 |
|---|---|---|
| 2s，无 promisc | 0.51 Gbps / 84,945 帧 | 0 丢包，无异常 |
| 10s，无 promisc | 0.54 Gbps / 447,855 帧 | 0 丢包，无异常 |
| 2s，**开 promisc** | 0.48 Gbps / 79,816 帧 | 0 丢包，无异常 |
| 10s，**开 promisc** | 0.42 Gbps / 353,446 帧 | 0 丢包，无异常 |

全程无 DMAR/IOMMU fault、无 xHCI TRB 错误、无 Host System Error，19 个 USB 设备始终在线。

## 4. Chelsio t6-config 固件配置

现象：`cxgb4 0000:06:00.4: Direct firmware load for cxgb4/t6-config.txt failed with error -2`，
驱动回退到 "Firmware Default"。

原因：驱动在 **initramfs 阶段（1.5s）** 就 probe，而 initramfs 里只有 t6fw.bin，没有 t6-config.txt；
`/etc/modprobe.d/blacklist-cxgb4.conf` 的延迟加载意图在 initramfs 阶段没有生效。
（`/etc/systemd/system/cxgb4-late.service` 负责之后 modprobe + iSCSI 登录 + mount /mnt/iscsi0。）

修复：新增 initramfs hook `/etc/initramfs-tools/hooks/cxgb4-fw`，把
`t6-config.txt` 与 `configs/t6-config-default.txt` 拷入 initramfs，然后 `update-initramfs -u -k all`。

校验：

```
# lsinitramfs /boot/initrd.img-$(uname -r) | grep cxgb4
usr/lib/firmware/cxgb4/configs/t6-config-default.txt
usr/lib/firmware/cxgb4/t6-config.txt
usr/lib/firmware/cxgb4/t6fw-1.27.5.0.bin
...
```

确认生效需下次重启后看 dmesg 应为
`Successfully configured using Firmware Configuration File "t6-config"`（不再是 "Firmware Default"）。

## 5. BIOS：**不要升级**

当前 BIOS M.80（B760M GAMING PLUS WIFI DDR4，2026-05-18）是**刻意保留**的版本：
该版本专门阻止 CSME 拒绝嵌入式 CPU 启动。升级 BIOS 可能导致本机无法点亮，故维持现状。

---

## 6. 补充（2026-10-23）：30 分钟 XDP 烤机中的 USB 掉线不是故障

2026-10-23 00:01 完成的 XDP 30 分钟线速烤机中，测试第 1455 秒出现 USB Hub 整链断开
（18→10 设备，之后未恢复）。**经确认是人工拔掉该 Hub 的供电**（当时为安装辅助风扇），
不是硬件/驱动故障：

- 断开范围恰好是该 Hub 的 USB2 + USB3 整个供电域，符合"拔电"特征；
- PC 全程未死机、未重启，数据面丢包始终为 0；
- 除这次人为断电外，30 分钟持续 10G 线速期间 USB 无任何自发异常。

因此**不要**把这次掉线计入"USB 高负载不稳定"的证据。本文件 §1–§4 记录的是
2026-10-22 晚 Chelsio 时期的真实故障（xHCI 事件环破坏 / HC died / 整机硬挂），与此无关。
详见 `XDP-稳定性-30min.md` §3。
