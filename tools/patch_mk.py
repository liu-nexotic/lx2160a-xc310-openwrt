p="/home/administrator/lx2160a/openwrt/target/linux/armsr/image/Makefile"
s=open(p).read()
ins="\t-$(CP) $(STAGING_DIR_ROOT)/boot/. $@.boot/boot/\n"
new=ins+"\t$(INSTALL_DIR) $@.boot/efi/openwrt/dtb\n\t-$(CP) $(KDIR)/arch/arm64/boot/dts/freescale/fsl-lx2160a-rdb.dtb $@.boot/efi/openwrt/dtb/\n"
assert ins in s, "anchor not found"
if "fsl-lx2160a-rdb.dtb" not in s:
    s=s.replace(ins,new); open(p,"w").write(s); print("patched")
else:
    print("already")
