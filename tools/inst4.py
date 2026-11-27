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
print(send("apk add --allow-untrusted /tmp/i18n-base.apk /tmp/i18n-firewall.apk /tmp/i18n-package-manager.apk 2>&1 | tail -3",20))
print(send("ls /usr/lib/lua/luci/i18n/ | head -4",4))
print(send("uci set luci.main.lang='zh_cn'; uci commit luci; /etc/init.d/uhttpd restart; echo LANG_DONE",8))
p.close()
