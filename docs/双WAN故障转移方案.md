# 双 WAN 故障转移方案（生产环境，2026-10-24 实施并验证）

## 一、网络拓扑
| 接口 | 角色 | 地址 | 说明 |
|---|---|---|---|
| eth1 | LAN / 管理 | 192.168.120.1/24 | SSH、Web 管理 |
| eth2 | WAN（**主**） | PPPoE 100.64.x.x | 账号 `<PPPOE_USER>` |
| eth3 | swan（**备**） | DHCP 192.168.110.8/24 | 上游 192.168.110.1 |
| pppoe-wan | 主上行实例 | 100.64.x.x | 对端 100.64.0.1 |

## 二、切换机制（三层）

### 1) 路由 metric（链路级，秒级/瞬时）
```
/etc/config/network
  config interface 'wan'   → option metric '10'   # 主
  config interface 'swan'  → option metric '20'   # 备
```
效果：两条默认路由同时存在，主路由消失瞬间内核自动用备路由（实测 5 秒内）。

### 2) 健康检查（软故障，约 15 秒判定）
`/usr/bin/wan-failover.sh`（procd 守护，`/etc/init.d/wan-failover` 已 enable）：

- 探测：`223.5.5.5`，通过专属 `/32` 路由强制走 wan（不受默认路由干扰）
- 间隔 5s，连续 3 次失败 → 判定 wan 故障
- 切换：`wan` 默认路由 metric 提到 **1000**（备路由 20 立即生效）
- 恢复：metric 恢复 **10**
- 每次切换清空 conntrack（`echo f > /proc/net/nf_conntrack`）
- 日志：`/tmp/wan-failover.log` + syslog 标签 `wan-failover`
- 状态文件：`/tmp/wan_failover.state`（up/down）

### 3) 防火墙/NAT
`/etc/config/firewall` 的 `wan` zone 已包含 `wan` + `swan`，`masq '1'`，
两条上行都做 NAT，切换时无需改防火墙。

## 三、实测结果（2026-10-24 13:22）

| 阶段 | 默认路由 | 状态 | 连通性 |
|---|---|---|---|
| 正常 | pppoe-wan metric 10 | up | 5.8ms |
| `ifdown wan` 后 5s | eth3 metric 20 | up→（20s 后 down） | **8.2ms，0% 丢包** |
| `ifup wan` 后 5s | pppoe-wan metric 10 | up | 5.8ms |

结论：**切换过程对用户完全无感**（延迟从 5.8ms 变为 8.2ms，无丢包）。

## 四、运维要点
- 查看状态：`cat /tmp/wan_failover.state`、`ip route show default`
- 查看日志：`logread | grep wan-failover` 或 `cat /tmp/wan-failover.log`
- 手动重启服务：`/etc/init.d/wan-failover restart`
- 临时禁用：`/etc/init.d/wan-failover stop && /etc/init.d/wan-failover disable`
- 调整阈值：编辑 `/usr/bin/wan-failover.sh` 里的 `THRESH`/`INTERVAL`/`PROBE`
- 备份：`/etc/config/network.bak-*`

## 五、注意事项
1. 切换会清 conntrack，**已建立的 TCP 连接会中断**（新连接无影响）
2. swan 的上游（192.168.110.1）需能 NAT 或回程路由 192.168.120.0/24
3. 若 PPPoE 账号异常（认证失败），不会自动重试切换以外的操作，需人工检查
4. 该方案不依赖 mwan3（系统无 opkg），纯脚本实现，便于审计

---

## 六、附加静态路由：10.25.0.0/24 → swan（2026-10-24 13:30）

### 配置（/etc/config/network）
```
config route
	option interface 'swan'
	option target '10.25.0.0/24'
	option gateway '192.168.110.1'
```

### 生效结果
```
10.25.0.0/24 via 192.168.110.1 dev eth3 proto static metric 20
ip route get 10.25.0.1 → dev eth3 src 192.168.110.8
```

### 说明
- 该路由**固定走 swan 上行**，不受 wan/swan 主备切换影响
- 原来的旧配置是 `option type 'local'` + gateway 指向自身(192.168.110.8)，语义不对，已删除重建
- 注意：`/etc/init.d/network reload` 之后 netifd 不会重新安装该静态路由（DHCP 接口的 reload 缺陷），
  需要 `/etc/init.d/network restart` 或 `ifup swan`；开机正常流程会自动安装
