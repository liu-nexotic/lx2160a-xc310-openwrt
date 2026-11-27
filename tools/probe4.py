import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.5)
print("WAKE:",repr(rd(3))[:150])
p.write(b"ls /sys/class/net/br-lan/brif/; echo ===; ip -br link | grep -E 'eth|br'\n")
print(rd(5))
p.close()
