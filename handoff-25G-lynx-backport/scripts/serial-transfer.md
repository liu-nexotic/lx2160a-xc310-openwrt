# 串口传文件到板（dropbear 无 sftp，SSH 断链时的唯一通道）

板串口：`/dev/ttyUSB1` = CH340 ↔ ttyAMA0 @115200。工具：`~/.local/bin/ser`、`sercmd.py`（本机已装）。

## 方法：printf 八进制分块直写（已实战验证）

小文件（<2KB，如 ITB dtb 1104B）用此法，无需任何板上工具：

```bash
# 本机：把文件转成 printf 命令序列
python3 - <<'EOF' > /tmp/xcmds.txt
d=open("/本地文件路径","rb").read()
print("rm -f /root/目标文件")
for i in range(0,len(d),110):
    print("printf '%%b' '" + ''.join('\\%03o'%b for b in d[i:i+110]) + "' >> /root/目标文件")
print("md5sum /root/目标文件")
EOF

# 逐条经串口下发
ser 'rm -f /root/itb_fixed.dtb' 5
while read -r L; do ser "$L" 6 >/dev/null; sleep 0.2; done < /tmp/xcmds.txt
ser 'md5sum /root/目标文件'   # 比对本地 md5sum
```

## 注意
- 板上 busybox **无 base64 / xxd / od / python3**，只有 printf（内置）可用；
- `ser` 命令里**不要带管道符 `|`**（会被本机 shell 吞掉，报"未找到命令"）；需要过滤就 `ser '命令 > /tmp/f'` 再 `ser 'cat /tmp/f'`；
- 串口登录态会掉：脚本前先 `ser 'echo ok'`，掉登录则手动 `root` + 口令（见 README 凭据）；
- **勿对 /dev/ttyUSB* 做输出重定向**（历史教训：会创建同名普通文件挡驱动）。

## 大文件（>2KB，如内核 vmlinux）
别走串口。走 SSD：拆盘挂到本机 `wsl --mount --bare` 或本机直挂，loop 挂载 ESP 分区替换 `/efi/openwrt/vmlinux` 与 `grub.cfg`（流程见《开发进度》§8）。
