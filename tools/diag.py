import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\x03\n"); time.sleep(0.3); rd(1)
p.write(b"echo SHELL_OK\n"); time.sleep(0.3); print("wake:",rd(2).strip()[-40:])
p.write(b"ping -c1 -W2 192.168.120.104\n"); time.sleep(0.3); print("ping:",rd(6).strip()[-120:])
p.close()
