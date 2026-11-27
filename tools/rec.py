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
print(send("ip link show type dpaa2 2>/dev/null | grep -E '^[0-9]'; ls /sys/class/net/",4))
print(send("echo 'dpni.0' > /sys/bus/fsl-mc/driver_probe 2>/dev/null; ifup lan 2>&1 | head -1; sleep 3; ip -br link",8))
p.close()
