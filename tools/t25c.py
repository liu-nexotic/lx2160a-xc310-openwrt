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
p.write(b"\r\n"); time.sleep(0.5); rd(2)
print(send("ip netns exec n1 ping -c2 -W2 10.99.1.2 2>&1 | tail -1",8))
print(send("grep receiver /tmp/tcp1.txt | tail -1",4))
p.close()
