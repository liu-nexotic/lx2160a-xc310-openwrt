import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"reboot\n"); time.sleep(1)
rd(30)
# wait board back
for i in range(20):
    p.write(b"\r\n"); time.sleep(0.3)
    o=rd(2)
    if "root@OpenWrt" in o: break
p.write(b"ip -br link; echo ===; ethtool eth2 | grep -E 'Speed|link'; ethtool eth3 | grep -E 'Speed|link'; echo CHK_END\n")
print(rd(10))
p.close()
