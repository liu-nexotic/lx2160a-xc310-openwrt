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
print(send("brctl delif br-lan eth2; brctl delif br-lan eth3; ip addr add 10.99.1.1/24 dev eth2; ip addr add 10.99.1.2/24 dev eth3; ping -c2 -W1 -I eth2 10.99.1.2 | tail -2",10))
print(send("iperf3 -s -B 10.99.1.2 -p 5202 -D; sleep 1; iperf3 -c 10.99.1.2 -B 10.99.1.1 -p 5202 -t 8 2>&1 | tail -3",20))
p.close()
