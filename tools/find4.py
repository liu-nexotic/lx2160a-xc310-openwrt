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
print(send("ls /sys/bus/fsl-mc/devices/dpni.0/net/; cat /sys/class/net/teql0/ifindex 2>/dev/null; ip link | grep -c :; echo ===REBOOT_PLAN===",5))
p.close()
