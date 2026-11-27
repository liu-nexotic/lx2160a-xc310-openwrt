import time,serial
p=serial.Serial("/dev/ttyUSB1",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
def send(c,w):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
p.write(b"\r\n"); time.sleep(0.3); rd(1)
print(send("sed -i '/ports .eth2/d; /ports .eth3/d' /etc/config/network; grep -A8 config.device /etc/config/network",5))
print(send("cat >> /etc/config/network <<'EOF'\n\nconfig interface 'test2'\n    option proto 'none'\n    option device 'eth2'\n\nconfig interface 'test3'\n    option proto 'none'\n    option device 'eth3'\nEOF\ngrep -A4 test2 /etc/config/network",6))
print(send("ifup lan 2>&1 | head -1; echo LAN_UP; ls /sys/class/net/br-lan/brif/",5))
p.close()
