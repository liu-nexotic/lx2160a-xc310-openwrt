# from-winbuild 回拉清单（2026-10-21，源：win 构建机 192.168.120.106）

## 来源与做法
- 构建实体在 Administrator 名下 WSL2 Ubuntu 的 vhdx 里：
  `C:\Users\Administrator\AppData\Local\wsl\{3cb40a16-f232-444f-809b-0cfd85e3ef17}\ext4.vhdx`（虚拟 82.6G，实际用 75G）
- 处置过程（对原环境的改动，若 win 机复活需知晓）：
  1. **禁用了计划任务 `\llama-wsl-keepalive`**（它循环起 `wsl -d Ubuntu -- sleep infinity` 死锁 vhdx；如需 llama 服务：`Enable-ScheduledTask -TaskName llama-wsl-keepalive`）
  2. 杀掉了当时的 keepalive 进程树（无构建在跑）
  3. **重启了 WSLService**（解锁 vhdx 所需）
  4. 以 openssh 身份 `wsl --import xcbuild C:\WSL\xcbuild <vhdx> --vhd`（**in-place 注册，不复制不移动数据**，Administrator 的 Ubuntu 注册未动；如需清除：`wsl --unregister xcbuild` 注意确认它删的是注册不是盘）

## 拉回内容
| 文件 | 内容 | 说明 |
|---|---|---|
| root-components.tar | /root/uc-root(libucontext 运行时)、accel-root(accel-ppp 打包根)、aarch64-tc.cmake(交叉工具链文件) | v5-A/accel-ppp 的家底 |
| accelppp-scripts.tar | accelppp/(源码+libucontext 源码 17M)、certs、build_v3/v4/rebuild*/dl_fw.sh、.bashrc/.zshrc | 构建脚本与证书 |
| misc-logs.tar | /tmp/build*.log、~/.ssh | 构建日志 |
| lx2160a-tree.tar | ~/lx2160a/openwrt 整树（armsr/armv8 生产树：含 .git/.config/dl/bin/build_dir/staging_dir/target/package）| **主资产**；v4 FINAL5 镜像在其 bin/targets/armsr/armv8/（ext4-combined-efi.img 233M + kernel.bin 23M + initramfs 54M） |
| x86-tree.tar | ~/openwrt 整树（x86/64 测试树，含 583M linux-firmware 下载缓存）| 早期 v1-v3 试验树 |

## 校验方法
- `tar tvf xxx.tar | wc -l` 完整性 + 计数（见 pull.log 时序）
- 解压示例：`tar xf lx2160a-tree.tar -C /path/openwrt-rebuild/`

## 完整性校验（2026-10-21 14:52）
- lx2160a-tree.tar：16,844,236,800 B，**741,423 条目，0 错误**
- x86-tree.tar：16,525,076,480 B，**654,518 条目，0 错误**
- 其余小 tar 均 tar tf 通过

## 提速调查结论（25G/iWARP）
| 路径 | 实测 | 结论 |
|---|---|---|
| WSL→sshd→ssh→detest（本次所用） | 58-68 MB/s | ✅ 能用，慢 |
| 原生 sshd `type file`（无 WSL） | 68 MB/s | **Windows OpenSSH 单流顶格≈68MB/s** |
| 4 并发 ssh 流 | 合计仍 ~68 MB/s | 多流不加速（sshd 进程级限制） |
| HTTP：Windows curl ← detest | **1.74 GB/s** | 物理链路 25G 无瓶颈 |
| detest CIFS 写 → .123 | 902 MB/s | 目的盘无瓶颈 |
| WSL→nc 外推→detest | **95 MB/s** | 无 root 可用；WSL NAT 出向，比 ssh 快 1.4× |
| SMB：detest → .106 C$ | tree connect 即 RST | Windows 侧 SMB 入站被拦（Private 域/LAN 防火墙规则），未深修 |
| 入站 portproxy→WSL:8099 | RST | WSL 新版 **Hyper-V 防火墙**拦 WSL 入站（Set-NetFirewallHyperVVMSetting 可放） |

- **iWARP 现状**：两端 RNIC 都在（detest: Marvell/QLogic iwp6s0f4 ACTIVE；win: HPE 622FLR 双口 RDMA=True），但 SMB Direct 需两端 SMB 实现都支持 RDMA——**Linux 主线内核 cifs 客户端无 RDMA 传输**（需 out-of-tree smbd，要 root），Samba 服务端也没有 RDMA；本会话 NoNewPrivs=1 封 root → iSER/NVMe-oF/smbd 全不可行。若 .123 是 Windows 且开了 RDMA，**从 win(.106) 直接 SMB 挂载 .123 可走 SMB Direct**（win 端 New-SmbMapping，测 `Get-SmbConnection` 的 Transport 列）——本次因缺 .123 凭据未验证。
- **后续 P1 内核模块回传建议**：量小（几十 MB），ssh 够用；大文件用 **WSL→nc 外推 95MB/s**：detest 起 `nc -l -p 9999 > 文件`，win 上 `wsl.exe -d xcbuild -u root -- bash -c "nc -q 1 192.168.120.110 9999 < 路径"`。

## win 机关机记录
- 关机发起时间：2026-10-21 14:5x（本文档补记于 pull.log 之后）
- 清理：已删 portproxy:8099 + 防火墙规则 xcbuild-http-8099 + C:\bw.bin + C:\probe-out.txt
- 保留在 win 上的变更：xcbuild 注册（in-place 指向原 vhdx）、llama-wsl-keepalive **禁用态**
- 命令：`shutdown /s /t 15`（openssh 管理员会话发起）
