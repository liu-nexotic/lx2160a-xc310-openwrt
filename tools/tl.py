import time,serial
p=serial.Serial("/dev/ttyUSB1",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\n"); time.sleep(1)
o1=rd(4); print("ECHO1:",repr(o1)[-160:])
p.write(b"echo ALIVE_$(date +%s)\n"); time.sleep(2)
print("ECHO2:",repr(rd(6))[-160:])
p.close()
