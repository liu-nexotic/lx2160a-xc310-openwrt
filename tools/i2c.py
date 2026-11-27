import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(1)
for c in [
 "ls /sys/class/i2c-dev/ 2>/dev/null; grep -i i2c /proc/devices",
 "echo ===SCAN===; for b in /dev/i2c-*; do echo -n \"$b: \"; busybox i2cdetect -y -q ${b#/dev/i2c-} 2>/dev/null | tail -8 | tr -s \" \" | head -8; done",
 "echo ===DTI2C===; ls -d /proc/device-tree/soc/*i2c* 2>/dev/null",
]:
    p.write((c+"\n").encode()); time.sleep(0.3); print(rd(10))
p.close()
