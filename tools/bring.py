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
print(send("ip link set lo up; ifup lan 2>/dev/null; ip link set eth2 up; ip link set eth3 up",6))
print(send("dmesg | grep -aE 'dpni|eth[02]|Link Event' | tail -8",5))
import time as t; t.sleep(6)
print(send("ip -br link | grep -E 'eth2|eth3'",4))
print(send("for e in eth2 eth3; do echo $e carrier=$(cat /sys/class/net/$e/carrier 2>/dev/null); done; for e in eth2 eth3; do echo ==$e==; ethtool $e | grep -E 'Speed|Link detected'; done",8))
p.close()
