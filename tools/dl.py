import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
rd(0.5)
p.write(b"wget -q -O /tmp/x.gz http://172.23.80.1:8888/xc310.dtb.gz; echo RC_$?; wc -c /tmp/x.gz\n")
time.sleep(0.3)
print(rd(12))
p.close()
