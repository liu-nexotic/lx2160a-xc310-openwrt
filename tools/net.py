import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(1.5)
p.write(b"ip -br addr; echo ===; uci show network.lan 2>/dev/null; echo ===; netstat -lntp 2>/dev/null | head -8\n")
print(rd(6))
p.close()
