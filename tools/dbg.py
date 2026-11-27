import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
p.write(b"\n"); time.sleep(0.5)
o=b""; e=time.time()+3
while time.time()<e:o+=p.read(4096)
print("PROBE:",repr(o.decode(errors="replace"))[:300])
p.write(b"echo HELLO_$((1+1))\n"); time.sleep(0.5)
o=b""; e=time.time()+3
while time.time()<e:o+=p.read(4096)
print("ECHO:",repr(o.decode(errors="replace"))[:300])
p.close()
