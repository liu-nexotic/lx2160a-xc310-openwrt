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
print(send("pkill -f iperf3; ip netns exec n1 ip link del eth2 2>/dev/null; ip netns exec n2 ip link del eth3 2>/dev/null; ip netns del n1; ip netns del n2; ifup lan; sleep 2; ip -br link | grep -E 'eth|br'; echo RESTORED",12))
p.close()
