import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"reboot\n"); time.sleep(0.5); rd(40)
for i in range(30):
    p.write(b"\r\n"); time.sleep(0.3)
    o=rd(2)
    if "root@OpenWrt" in o: break
p.write(b"ip -br link; echo ===; for e in eth0 eth1 eth2 eth3; do echo $e: carrier=$(cat /sys/class/net/$e/carrier 2>/dev/null) speed=$(ethtool $e 2>/dev/null | grep Speed | tr -s \" \\t\" \" \"); done\n")
print(rd(10))
p.close()
