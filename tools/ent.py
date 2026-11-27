import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\n")
import re
t=rd(15)
clean=re.sub(r"\x1b\[[0-9;]*[A-Za-z]|\[[0-9;?]*[A-Za-z]","",t)
print(clean[-800:])
p.close()
