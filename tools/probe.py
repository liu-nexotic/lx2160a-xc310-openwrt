import sys,time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def send(c,w=2.0):
    p.write((c+"\n").encode()); time.sleep(0.15)
    e=time.time()+w; o=b""
    while time.time()<e: o+=p.read(2048)
    return o.decode(errors="replace")
print(send("printf '\x41\x42\x43\x0a' > /tmp/t2.bin; hexdump -C /tmp/t2.bin; /bin/busybox gzip -h 2>&1|head -1",4))
p.close()
