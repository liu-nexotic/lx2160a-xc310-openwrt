# accel-ppp 交叉编译归档目录

本目录本地存放 v5 固件阶段交叉编译的 `accel-ppp` 产物与上游源码包（已通过 `.gitignore` 排除二进制压缩包）：

- `accel-ppp-aarch64.tar.gz`：`accel-pppd` / `accel-cmd`、24 个功能模块及 `libucontext` 运行库（OpenWrt musl 适配）
- `accel-ppp-master.tar.gz`：上游 `accel-ppp` 源码归档
- `libucontext-master.tar.gz`：上游 `libucontext` 源码归档（补齐 musl 缺失的 `getcontext`/`makecontext`）

构建与集成步骤详见 [`../../docs/v5-固化清单-2026-10-12.md`](../../docs/v5-固化清单-2026-10-12.md)。
