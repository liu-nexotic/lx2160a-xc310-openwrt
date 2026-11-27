# XDP 快速转发工具（XC310 / LX2160A）

## 文件
- `/usr/bin/xdprelay`  aarch64 静态 XDP 加载器（附带 eBPF 程序：把指定入口口的全部帧 redirect 到出口口）
- `/root/xdp-tools/xdp-on.sh`   启用（默认 10 分钟后自动卸载）
- `/root/xdp-tools/xdp-off.sh`  手动卸载

## 用法
```sh
/root/xdp-tools/xdp-on.sh 10      # eth3 -> eth2，10 分钟后自动卸载
/root/xdp-tools/xdp-off.sh        # 立即卸载
```

## 重要
- 挂上以后 **eth3 的所有入向帧都被转到 eth2**，板子自身的 LAN（SSH/路由）会中断，
  这是测试/演示模式，不是生产转发逻辑。
- 因此脚本自带定时自动卸载（安全绳）；**不要**做成开机自启。
- 卸载后 LAN 立即恢复，无需重启。

## 实测性能（2026-10-22，PC 端 Intel XXV710 打流）
| 场景 | 结果 |
|---|---|
| 1514B 单流 | 813,671 pps / **9.855 Gbps**，100 万帧丢 16 帧（0.0016%） |
| 64B 单流 | 板子入口上限 ~1.26 Mpps（DPAA2 单队列每帧 0.79µs） |
| 64B 多流（16/32 流） | ≥2.0 Mpps 零丢包 |
| 双口双向聚合 | 发送 3.73 Mpps，转发 99.7%，`nobuffer` 零增长 |

## 已知限制
- 单条流固定落一个 RX 队列，上限约 1.26–1.7 Mpps；多流可扩展到 ≥3.7 Mpps。
- 若要反向（eth2->eth3）测试，eth2 不在网桥里，需先 `ip link set eth2 promisc on`。
