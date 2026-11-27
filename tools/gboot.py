import time,serial,re
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return re.sub(r"\x1b\[[0-9;]*[A-Za-z]|\[[0-9;?]*[A-Za-z]","",o.decode(errors="replace"))
p.write(b"linux /efi/openwrt/vmlinux root=PARTUUID=ad1c2400-9848-dd38-1ba2-64aa0826b702 rootwait earlycon console=ttyAMA0,115200 noinitrd\n")
time.sleep(2); print("L:", rd(4)[-200:])
p.write(b"devicetree /efi/openwrt/dtb/fsl-lx2160a-rdb.dtb\n")
time.sleep(1); print("D:", rd(3)[-120:])
p.write(b"boot\n")
time.sleep(5)
print("BOOT:", rd(20)[-600:])
p.close()
