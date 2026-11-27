import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
def send(c):
    d=c.encode()
    for i in range(0,len(d),96):
        p.write(d[i:i+96]); time.sleep(0.03)
p.write(b"\r\n"); time.sleep(0.3); rd(1)
heredoc = (
"cat > /etc/config/network <<'EOF'\n"
"config device\n"
"    option name 'br-lan'\n"
"    option type 'bridge'\n"
"    list ports 'eth0'\n"
"    list ports 'eth1'\n"
"    list ports 'eth2'\n"
"    list ports 'eth3'\n"
"\n"
"config interface 'lan'\n"
"    option device 'br-lan'\n"
"    option proto 'dhcp'\n"
"    option delegate '0'\n"
"EOF\n"
)
send(heredoc)
time.sleep(0.5); rd(2)
send("uci validate network 2>&1; /etc/init.d/network restart\n")
time.sleep(8)
send("ip -br link; echo ===; ifstatus lan | grep -E '\"up\"|available|code|ipv4\"|address' | head -8\n")
print(rd(10))
p.close()
