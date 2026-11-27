# firmware-v6：XDP 快速转发固化包

日期：2026-10-23
基线：firmware-v5（OpenWrt armsr armv8, 6.18.55 内核）
**本包未刷入板卡**（不拆盘），仅作为归档；板卡当前系统已同步安装相同工具。

## 1. 本版新增

| 内容 | 路径 | 说明 |
|---|---|---|
| XDP 加载器 | `/usr/bin/xdprelay` | aarch64 静态二进制（278,920 B），把入口口所有帧 redirect 到出口口 |
| 启用脚本 | `/root/xdp-tools/xdp-on.sh` | 默认 10 分钟自动卸载（安全绳） |
| 卸载脚本 | `/root/xdp-tools/xdp-off.sh` | 立即卸载 |
| 说明 | `/root/xdp-tools/README.md` | 用法、实测数据、限制 |

## 2. 为什么这样"固化"

- **不做开机自启**：XDP 挂载后 eth3 的全部入向帧被转到 eth2，板卡自身 LAN（SSH/路由）会中断，
  属于测试/演示用快速路径，不能作为默认转发逻辑。
- 脚本自带定时自动卸载，避免"挂了以后必须冷启动"——本项目明确要求
  **不能出现需要冷启动才能恢复的状态**。

## 3. 用法

```sh
/root/xdp-tools/xdp-on.sh 10     # eth3 -> eth2，10 分钟后自动卸载
/root/xdp-tools/xdp-off.sh       # 手动卸载
```

反向测试（eth2 -> eth3）前需：`ip link set eth2 promisc on`

## 4. 实测数据（2026-10-22 晚）

| 场景 | 结果 |
|---|---|
| 1514B 单流 10G 线速 | 813,671 pps / **9.855 Gbps**，100 万帧丢 16 帧（0.0016%） |
| 64B 单流 | 入口上限 ~1.26 Mpps（DPAA2 单队列每帧约 0.79 µs） |
| 64B 多流（16/32） | ≥2.0 Mpps 零丢包 |
| 双口双向聚合 | 发送 3.73 Mpps，转发 99.7%，`nobuffer` 零增长 |
| 30 分钟稳定性 | 见 `XDP-稳定性-30min.md` |

## 5. 包内容

```
firmware-v6/
├── openwrt-armsr-armv8-generic-ext4-combined-efi.img.gz   （已写入 /usr/bin/xdprelay + /root/xdp-tools）
├── openwrt-armsr-armv8-generic-rootfs.tar.gz              （同上）
├── xdp-tools/                                             （单独一份，便于推送）
│   ├── xdprelay
│   ├── xdp-on.sh
│   ├── xdp-off.sh
│   └── README.md
├── sha256sums
└── README.md（本文件）
```

## 6. 回滚

不涉及内核/GRUB/DTB 改动；如需去掉 XDP 工具，删除上述 4 个文件即可，板卡行为与 v5 完全一致。
