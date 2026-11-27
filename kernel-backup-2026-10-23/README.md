# 内核镜像备份目录（2026-10-23）

本目录本地存放板卡 ESP 分区备份的两版内核镜像（大体积二进制已通过 `.gitignore` 排除）：

- `vmlinux-6.18.55-current-20261008.img`（22.3 MB）：OpenWrt 主线 6.18.55 生产内核（带 EFI Stub）
- `vmlinux-5.10-lsdk.img`（37.0 MB）：NXP LSDK 21.11（Linux 5.10.72）对照测试内核
