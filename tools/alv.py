import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
p.write(b"\n"); time.sleep(0.5)
print("PROBE:", repr(rd(3))[:200])
p.write(b"echo PING_$((3+4))\n")
print("PING:", repr(rd(3))[:200])
p.close()
