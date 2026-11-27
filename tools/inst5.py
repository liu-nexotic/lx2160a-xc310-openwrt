import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.5)
print("AFTER:",rd(6).strip()[-300:])
p.write(b"ls /usr/lib/lua/luci/i18n/ 2>/dev/null | head -4; apk info 2>/dev/null | grep i18n | head -4; echo V1_END\n")
print(rd(8))
p.close()
