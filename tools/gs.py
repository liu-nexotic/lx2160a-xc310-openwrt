import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=5):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
print(sc("grep -rn 'boot completed with error' /lib/modules/6.18.55/ 2>/dev/null | head -2; echo G1",4))
p.close()
