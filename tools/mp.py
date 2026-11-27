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
send("ip netns exec n1 iperf3 -c 10.99.1.2 -p 5203 -t 6 -P 4 > /tmp/p4.txt 2>&1; ip netns exec n1 iperf3 -c 10.99.1.2 -p 5203 -t 5 -u -b 0 > /tmp/udp.txt 2>&1; echo DONE",32)
print(rd(4))
print(send("grep -E 'SUM.*receiver' /tmp/p4.txt | tail -1; tail -2 /tmp/udp.txt | head -1",5))
print(send("mpstat-p 4 2>/dev/null | tail -2; top -bn1 | head -6 | tail -3",5))
p.close()
