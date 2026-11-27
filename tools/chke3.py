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
print(send("ls /sys/bus/fsl-mc/devices/ | grep dpni; ip link show | grep -c eth; ls /sys/class/net/",5))
print(send("ip link show eth3 2>&1 | head -1",3))
p.close()
