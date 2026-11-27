import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=4):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
print(sc("busybox devmem 0x08340000; busybox devmem 0x08340008; busybox devmem 0x0834000c",4))
p.close()
