import time,serial
p=serial.Serial("/dev/ttyUSB1",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
time.sleep(5)
acc=rd(10)
p.write(b"echo PINGRES: ; ip netns exec n1 ping -c2 -W2 10.99.1.2 2>&1 | tail -1\n")
acc2=rd(12)
p.write(b"echo TCPR: ; grep receiver /tmp/tcp1.txt | tail -1\n")
acc3=rd(6)
print((acc+acc2+acc3)[-700:])
p.close()
