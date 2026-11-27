import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(1)
for c in [
 "ethtool eth1",
 "echo ===MODINFO===; ethtool -m eth1 2>&1 | head -20",
 "echo ===MDIO===; ls /sys/bus/mdio_bus/devices/ 2>/dev/null; ls /sys/class/mdio_pm/ 2>/dev/null",
 "echo ===PHY===; ls -d /sys/bus/mdio*/devices/* 2>/dev/null | head",
]:
    p.write((c+"\n").encode()); time.sleep(0.25); print(rd(6))
p.close()
