import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=5):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
rd(0.5)
print("MC:",sc("dmesg | grep -aE 'MC boot' | head -2",3))
print("LINK:",sc("ip -br link show",4))
p.close()
