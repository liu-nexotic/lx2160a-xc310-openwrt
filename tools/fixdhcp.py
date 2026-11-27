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
 "uci -q delete network.lan.ifname",
 "uci add_list network.lan.ifname='eth0'",
 "uci add_list network.lan.ifname='eth1'",
 "uci add_list network.lan.ifname='eth2'",
 "uci add_list network.lan.ifname='eth3'",
 "uci commit network; /etc/init.d/network reload",
]:
    p.write((c+"\n").encode()); time.sleep(0.25); rd(3)
import time as t; t.sleep(8)
p.write(b"ip -br link; echo ===; ifstatus lan | grep -E 'up|available|NO_|\"ip\"\|device' | head -8\n")
print(rd(8))
p.close()
