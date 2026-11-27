import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=5):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
rd(0.5)
print(sc("dmesg | grep -aE 'MC boot|status 0x' | head -2",3))
print(sc("ip -br link show",4))
print(sc("ethtool eth0 2>/dev/null | grep -E 'Speed|Link|Supported' | head -8; echo ETHTOOL_DONE",5))
print(sc("cat /etc/board.d/* 2>/dev/null | head -3; uci show network 2>/dev/null | grep -E 'lan|wan' | head -8",4))
p.close()
