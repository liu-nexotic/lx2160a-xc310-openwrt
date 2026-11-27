import time,serial,re
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return re.sub(r"\x1b\[[0-9;]*[A-Za-z]|\[[0-9;?]*[A-Za-z]","",o.decode(errors="replace"))
p.write(b"c"); time.sleep(1)
print("AFTER c:", rd(3)[-200:])
p.write(b"ls (hd0,gpt1)/efi/openwrt\n"); time.sleep(1)
print("LS:", rd(3)[-300:])
p.close()
