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
print(send("iperf3 -c 10.99.1.2 -B 10.99.1.1 -p 5202 -t 6 -P 4 2>&1 | tail -2",25))
print(send("iperf3 -c 10.99.1.2 -B 10.99.1.1 -p 5202 -u -b 0 -t 5 -l 8960 2>&1 | tail -2",22))
p.close()
