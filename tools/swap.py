import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
def send(c,w):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
p.write(b"\r\n"); time.sleep(0.3); rd(1)
print(send("wget -q -O /tmp/new.dtb http://192.168.120.104:8888/xc310_v2.dtb; ls -la /tmp/new.dtb",10))
print(send("mkdir -p /mnt/esp; mount /dev/sda1 /mnt/esp; cp /tmp/new.dtb /mnt/esp/efi/openwrt/dtb/fsl-lx2160a-rdb.dtb; sync; umount /mnt/esp; echo ESP_UPDATED",10))
p.close()
