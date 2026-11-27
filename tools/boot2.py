import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
o=b""
e=time.time()+70
while time.time()<e:
    d=p.read(4096)
    if d:o+=d
open("/tmp/boot2.log","wb").write(o)
s=o.decode(errors="replace")
print("bytes:",len(o))
import re
t=re.sub(r"\x1b\[[0-9;]*[A-Za-z]|\[[0-9;?]*[A-Za-z]","",s)
for kw in ["NOSPACE","fsl_mc","fsl-mc","dpaa2","MC boot","Linux version","Booting","earlycon","ttyAMA0","kmodloader","init:","Failed","error"]:
    if kw in t:
        i=t.find(kw)
        print(f"[{kw}] ...{t[max(0,i-40):i+80]!r}...")
