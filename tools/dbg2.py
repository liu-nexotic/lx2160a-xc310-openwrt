import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(1)
p.write(b"uci show network.lan; echo ===DEV===; uci show network.@device; echo ===LOG===; logread | tail -12\n")
print(rd(8))
p.close()
