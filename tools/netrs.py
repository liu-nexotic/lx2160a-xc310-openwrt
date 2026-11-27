import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(1)
p.write(b"/etc/init.d/network restart; sleep 6; ip -br link; echo ===; ifstatus lan | head -14\n")
print(rd(18))
p.close()
