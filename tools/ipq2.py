import time,serial
p=serial.Serial("/dev/ttyUSB1",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
def send(c,w):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
p.write(b"\r\n"); time.sleep(0.3); rd(1)
print(send("uci set system.@system[0].hostname=xc310 2>/dev/null; ifstatus lan | grep -A2 ipv4-address | head -3",6))
print(send("ip -br addr show eth0; cat /sys/class/net/eth2/carrier /sys/class/net/eth3/carrier; echo C_END",5))
p.close()
