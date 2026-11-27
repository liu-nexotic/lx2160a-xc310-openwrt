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
print(send("ip link set eth2 down; ip link set eth3 down; ip netns add n1; ip netns add n2; ip link set eth2 netns n1; ip link set eth3 netns n2",6))
print(send("ip netns exec n1 ip addr add 10.99.1.1/24 dev eth2; ip netns exec n1 ip link set eth2 up; ip netns exec n2 ip addr add 10.99.1.2/24 dev eth3; ip netns exec n2 ip link set eth3 up; sleep 2; ip netns exec n1 ping -c2 -W2 10.99.1.2 | tail -1",10))
print(send("ip netns exec n2 iperf3 -s -B 10.99.1.2 -p 5400 -D; sleep 1; ip netns exec n1 iperf3 -c 10.99.1.2 -p 5400 -t 6 > /tmp/tcp1.txt 2>&1; tail -2 /tmp/tcp1.txt",20))
p.close()
