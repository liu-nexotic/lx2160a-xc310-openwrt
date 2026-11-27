import time,serial
p=serial.Serial("/dev/ttyUSB1",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
def send(c,w):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
p.write(b"\r\n"); time.sleep(0.5); print("W:",repr(rd(2))[-80:])
print(send("dmesg -n 1; ifstatus lan 2>/dev/null | grep -A2 ipv4 | head -3; ip -br link | grep -E 'eth[0-3]|br'",8))
p.close()
