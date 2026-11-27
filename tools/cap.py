import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
o=b""; e=time.time()+75
while time.time()<e:
    o+=p.read(4096); time.sleep(0.1)
open("/home/administrator/lx2160a/serial2.log","wb").write(o)
s=o.decode(errors="replace")
import re
print("NOSPACE?", "NOSPACE" in s)
print("MC err lines:")
for l in s.splitlines():
    if re.search(r"fsl-mc|dpaa2|DPAA2|dprc|MC boot|error 0x3f|probe.*fail",l,re.I): print("  ",l[:140])
p.close()
