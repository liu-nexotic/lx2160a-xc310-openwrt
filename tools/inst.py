import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
def send(c,w=6):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
p.write(b"\r\n"); time.sleep(0.3); rd(1)
print(send("cd /tmp; for f in base firewall package-manager; do wget -q -O i18n-$f.apk http://192.168.120.104:8888/luci-i18n-$f-zh-cn-26.280.64122~4bc2f85.apk && echo DL_$f; done; ls -la i18n-*.apk",20))
print(send("apk add --allow-untrusted /tmp/i18n-base.apk /tmp/i18n-firewall.apk /tmp/i18n-package-manager.apk",12))
print(send("uci set luci.main.lang='zh_cn'; uci commit luci; /etc/init.d/uhttpd restart",6))
p.close()
