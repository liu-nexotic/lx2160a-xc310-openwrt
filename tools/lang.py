import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(1)
p.write(b"ls /usr/lib/lua* /usr/share/luci/i18n/ 2>/dev/null | head; uci show luci.main.lang; apk info 2>/dev/null | grep -i i18n | head -5\n")
print(rd(6))
p.close()
