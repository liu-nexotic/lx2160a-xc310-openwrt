import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=5):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
print(sc("ls /proc/device-tree/soc/ | grep -i mc",4))
print(sc("hexdump -C /proc/device-tree/soc/fsl-mc@80c000000/reg 2>/dev/null | head -3",4))
p.close()
