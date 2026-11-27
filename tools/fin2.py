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
print(send("ip link set eth2 master br-lan; ip link set eth3 master br-lan; ls /sys/class/net/br-lan/brif/",6))
print(send("ifstatus lan 2>/dev/null | grep -A2 ipv4-address | head -3",4))
p.close()
