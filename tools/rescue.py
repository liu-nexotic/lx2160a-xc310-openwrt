import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
rd(1)
p.write(b"\r\n"); time.sleep(0.5)
print("P1:",repr(rd(4))[:150])
p.write(b"dmesg -n 1\r\n"); time.sleep(0.5)
print("P2:",repr(rd(4))[:150])
p.write(b"ip link set eth2 nomaster; ip link set eth3 nomaster; echo UNBRIDGED\r\n"); time.sleep(1)
print("P3:",repr(rd(6))[-200:])
p.close()
