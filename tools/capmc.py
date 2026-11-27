import time,serial
p=serial.Serial("/dev/ttyUSB1",115200,timeout=0.3)
o=b"";e=time.time()+90
while time.time()<e:
    try:o+=p.read(4096)
    except Exception:pass
    time.sleep(0.1)
open("/tmp/bootmc.log","wb").write(o)
print("bytes",len(o))
s=o.decode(errors="replace")
for line in s.splitlines():
    if "MC-DPMAC" in line or "dpmac" in line.lower() and "Probed" not in line:
        print(line[:150])
