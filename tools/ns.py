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
print(send("ip link set eth2 nomaster; ip link set eth3 nomaster; ip netns add n1; ip netns add n2; ip link set eth2 netns n1; ip link set eth3 netns n2; echo NS_OK",8))
print(send("ip netns exec n1 ip addr add 10.99.1.1/24 dev eth2; ip netns exec n1 ip link set eth2 up; ip netns exec n2 ip addr add 10.99.1.2/24 dev eth3; ip netns exec n2 ip link set eth3 up; ip netns exec n1 ping -c2 -W1 10.99.1.2 | tail -2",12))
print(send("ip netns exec n2 iperf3 -s -B 10.99.1.2 -p 5203 -D; sleep 1; ip netns exec n1 iperf3 -c 10.99.1.2 -p 5203 -t 6 > /tmp/n1.txt 2>&1; grep receiver /tmp/n1.txt | tail -1",26))
p.close()
