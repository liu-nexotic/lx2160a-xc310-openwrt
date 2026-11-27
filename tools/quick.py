import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
o=b""
e=time.time()+15
while time.time()<e:
    d=p.read(4096)
    if d:o+=d
open("/tmp/quick.log","wb").write(o)
print("bytes:",len(o))
print(o.decode(errors="replace")[-600:])
p.close()
