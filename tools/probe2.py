import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
rd(0.5)
p.write(b"which wget uclient-fetch; echo Q_$?\n"); time.sleep(0.2)
print(rd(4))
p.close()
