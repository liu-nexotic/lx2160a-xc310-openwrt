import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
p.write(b"\r\n"); print(repr(rd(2))[:120])
p.write(b"escape\n"); print(repr(rd(2))[:120])
# maybe stuck at EFI stub - check if still in GRUB: send ESC to get menu then 'c'
p.write(b"\x1b"); print("ESC:",repr(rd(2))[:150])
p.close()
