import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def sc(c,w=4):
    p.write((c+"\n").encode()); time.sleep(0.2); return rd(w)
print(sc("echo MARK1; ls /sys/bus/fsl-mc/devices/ 2>/dev/null; echo MC_END",3))
print(sc("dmesg | grep -iE 'fsl-mc|dpaa2|dprc|dpmac' | tail -20",5))
print(sc("ip link show | grep -E '^[0-9]+:'",3))
p.close()
