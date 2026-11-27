import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(1.5)
for c in [
  "uci -q delete network.lan.device",
  "uci set network.lan.ifname='eth0 eth1 eth2 eth3'",
  "uci commit network",
  "/etc/init.d/network reload",
]:
    p.write((c+"\n").encode()); time.sleep(0.25); print(">$",c[:50]); print(rd(3))
p.close()
