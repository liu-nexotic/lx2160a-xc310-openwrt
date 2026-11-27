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
p.write(b"\r\n"); time.sleep(0.3); rd(2)
print(send("ip link set eth2 nomaster; ip link set eth3 nomaster; sleep 1; dmesg -n 1; ls /sys/class/net/br-lan/brif/",6))
print(send("cat /sys/class/net/eth2/carrier /sys/class/net/eth3/carrier 2>/dev/null; ifstatus lan | grep -A2 ipv4-address | head -3",4))
p.close()
