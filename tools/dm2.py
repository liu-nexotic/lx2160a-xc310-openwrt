import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=4):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
print(sc("ls -la /dev/mem; dd if=/dev/mem bs=1 skip=137650184 count=8 2>/dev/null | hexdump -C",5))
p.close()
