import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.3)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:
        try:o+=p.read(4096)
        except Exception:break
    return o.decode(errors="replace")
p.write(b"\r\n"); time.sleep(0.3); rd(1)
seq = (
"for i in 0 1 2; do uci -q set firewall.@zone[$i].input='ACCEPT'; uci -q set firewall.@zone[$i].forward='ACCEPT'; done; "
"uci set firewall.@defaults[0].input='ACCEPT'; uci set firewall.@defaults[0].forward='ACCEPT'; uci commit firewall\n"
"echo ===NFT===; nft list ruleset 2>/dev/null | wc -l\n")
p.write(seq.encode()); time.sleep(0.5)
print(rd(6))
p.write(b"nft list ruleset 2>/dev/null | head -5\n"); print(rd(4))
p.close()
