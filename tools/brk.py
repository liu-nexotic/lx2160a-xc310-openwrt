import time,serial
p=serial.Serial("/dev/ttyUSB1",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
for i in range(3):
    p.write(b"\x03\n"); time.sleep(0.4)
print("after ^C:",repr(rd(4))[-200:])
p.write(b"id\n"); print("id:",repr(rd(4))[-150:])
p.close()
