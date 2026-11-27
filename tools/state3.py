import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
p.write(b"echo HI_$((2+3))\n"); time.sleep(0.3)
print(repr(rd(4))[:220])
p.write(b"dmesg | tail -5\n"); time.sleep(0.3)
print(repr(rd(6))[:400])
p.close()
