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
print(send("ip -br link | grep -E 'eth2|eth3'; for e in eth2 eth3; do echo $e carrier=$(cat /sys/class/net/$e/carrier 2>/dev/null) speed=$(ethtool $e | grep -E 'Speed|Link detected' | tr -s ' \\t' ' '); done",8))
print(send("dmesg | grep -aE 'dpni.(1|0)|eth[23]' | tail -6",5))
p.close()
