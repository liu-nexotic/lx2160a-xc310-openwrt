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
print(send("ip link show br-lan | grep ether; cat /sys/class/net/br-lan/address",4))
print(send("ifstatus lan | grep -A2 ipv4-address | head -3; logread | grep -a udhcpc | tail -3",5))
p.close()
