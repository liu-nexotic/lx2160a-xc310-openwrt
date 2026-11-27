import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
def send(c,w):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
p.write(b"\r\n"); time.sleep(0.3); rd(1)
print(send("brctl showbr br-lan 2>/dev/null; echo ===; ifstatus lan | grep -E 'ifname|bridge' | head -4",5))
print(send("ifup lan; sleep 2; brctl showbr br-lan | tail -6; echo FINAL",8))
p.close()
