import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(2)
p.write(b"echo MARKER_A1; dmesg | grep -a 'MC boot' ; echo MARKER_B2\n"); time.sleep(0.3)
print(rd(6))
p.write(b"ip -br link\n"); print(rd(5))
p.close()
