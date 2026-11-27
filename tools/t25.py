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
print(send("ip link set eth2 up; ip link set eth3 up; ip addr add 10.99.1.1/24 dev eth2; ip addr add 10.99.1.2/24 dev eth3; ping -c1 -W1 -I eth2 10.99.1.2 | tail -1",8))
print(send("iperf3 -s -B 10.99.1.2 -p 5300 --one-off -D 2>/dev/null; iperf3 -s -B 10.99.1.2 -p 5301 --one-off -D 2>/dev/null; iperf3 -s -B 10.99.1.2 -p 5302 --one-off -D 2>/dev/null; iperf3 -s -B 10.99.1.2 -p 5303 --one-off -D 2>/dev/null; sleep 1; echo SRV_OK",6))
print(send("iperf3 -c 10.99.1.2 -B 10.99.1.1 -p 5300 -t 6 -P 1 --parallel 4 2>/dev/null > /tmp/mp4.txt || iperf3 -c 10.99.1.2 -B 10.99.1.1 -p 5300 -t 6 > /tmp/mp4.txt 2>&1; iperf3 -c 10.99.1.2 -B 10.99.1.1 -p 5301 -t 6 > /tmp/mp5.txt 2>&1; iperf3 -c 10.99.1.2 -B 10.99.1.1 -p 5302 -t 6 > /tmp/mp6.txt 2>&1; iperf3 -c 10.99.1.2 -B 10.99.1.1 -p 5303 -t 6 > /tmp/mp7.txt 2>&1; grep receiver /tmp/mp4.txt /tmp/mp5.txt /tmp/mp6.txt /tmp/mp7.txt | tail -8",35))
p.close()
