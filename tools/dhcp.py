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
 "uci show network.lan",
 "uci -q delete network.lan.ipaddr; uci -q delete network.lan.device; uci set network.lan.proto='dhcp'",
 "uci set network.lan.delegate='0'",
 "uci commit network",
 "/etc/init.d/network reload",
]:
    p.write((c+"\n").encode()); time.sleep(0.3); print(">>",c[:46]); print(rd(6))
p.close()
