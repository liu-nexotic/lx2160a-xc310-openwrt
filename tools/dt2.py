import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=4):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
print(sc("ls /proc/device-tree/",3))
print(sc("find /proc/device-tree -maxdepth 2 -iname '*mc*' 2>/dev/null",4))
p.close()
