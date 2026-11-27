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
 "echo ===DEV===; ls -la /dev/i2c-* 2>/dev/null",
 "echo ===DTSTATUS===; for d in /proc/device-tree/soc/i2c@*; do printf '%s status=' \"$(basename $d)\"; if [ -f $d/status ]; then tr -d \"\\0\" < $d/status; fi; echo; done",
 "echo ===DETECT===; which i2cdetect; ls -la /usr/sbin/i2cdetect 2>/dev/null",
]:
    p.write((c+"\n").encode()); time.sleep(0.3); print(rd(6))
p.close()
