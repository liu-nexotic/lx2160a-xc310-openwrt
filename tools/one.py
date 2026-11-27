import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
rd(0.5)
lines=open("/tmp/xfer2.txt").read().splitlines()
cmd=lines[0].replace(" >> /tmp/x.b64"," > /tmp/p00; echo M00OK")
print("len:",len(cmd))
p.write((cmd+"\n").encode())
out=rd(8)
print("OUT tail:",repr(out[-120:]))
print("M00OK present:", "M00OK" in out)
p.close()
