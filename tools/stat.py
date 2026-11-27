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
print(send("ip -br link; echo ===; for e in eth2 eth3; do echo $e: $(ethtool $e 2>/dev/null | grep -E 'Speed|Link detected' | tr -s ' '); done",8))
print(send("ps | grep -E 'rpcd|uhttpd' | grep -v grep; echo ===; ubus call rpcd ping 2>&1 | head -2",5))
p.close()
