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
print(send("echo dpni.0 > /sys/bus/fsl-mc/drivers/fsl_dpaa2_eth/bind; sleep 2; ip -br link | grep -E 'eth3|br'; dmesg | tail -2",6))
print(send("ip link set eth3 up; brctl addif br-lan eth3 2>&1; ifup lan; sleep 2; ip -br link | grep eth3",7))
p.close()
