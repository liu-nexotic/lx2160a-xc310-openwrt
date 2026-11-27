import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=4):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
print(sc("ls /proc/device-tree/ | grep -i mc; ls /proc/device-tree/fsl-mc@80c000000/ 2>/dev/null",3))
print(sc("hexdump -C /proc/device-tree/fsl-mc@80c000000/reg 2>/dev/null",3))
print(sc("ls /proc/device-tree/fsl-mc@80c000000/dprc@1 2>/dev/null; ls /proc/device-tree/fsl-mc@80c000000/portal@0 2>/dev/null",3))
p.close()
