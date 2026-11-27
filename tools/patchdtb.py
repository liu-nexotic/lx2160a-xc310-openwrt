import time,serial,re
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=5):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
print(sc("mkdir -p /mnt/esp; mount -t vfat /dev/sda1 /mnt/esp; echo MRC_$?",4))
print(sc("ls -la /mnt/esp/efi/openwrt/dtb/",3))
print(sc("cp /tmp/xc.dtb /mnt/esp/efi/openwrt/dtb/fsl-lx2160a-rdb.dtb; sync; ls -la /mnt/esp/efi/openwrt/dtb/; echo CP_DONE",6))
print(sc("umount /mnt/esp && echo UMOUNT_OK",3))
p.close()
