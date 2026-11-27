import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
p.write(b"dmesg -n 1\n"); time.sleep(0.5)
o=b"";e=time.time()+3
while time.time()<e:
    try:o+=p.read(4096)
    except Exception:break
print("quiet:",repr(o.decode(errors="replace"))[-120:])
p.close()
