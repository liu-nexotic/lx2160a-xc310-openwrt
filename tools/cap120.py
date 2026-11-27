import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
o=b""
e=time.time()+120
while time.time()<e:
    d=p.read(4096)
    if d:o+=d
open("/home/administrator/lx2160a/serial3.log","wb").write(o)
print("captured bytes:",len(o))
print(o.decode(errors="replace")[-1500:])
p.close()
