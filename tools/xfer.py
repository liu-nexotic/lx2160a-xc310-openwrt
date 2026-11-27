import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def drain(w=1.5):
    e=time.time()+w;o=b""
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def send(c,w=4.0,tries=3):
    for t in range(tries):
        p.write((c+"\n").encode()); time.sleep(0.2)
        out=drain(w)
        if "root@OpenWrt" in out or "BusyBox" in out: return out
        print(f"  retry {t+1}...")
    return out
print(send("rm -f /tmp/x.b64 /tmp/xc.dtb /tmp/xc.dtb.gz",2))
lines=open("/tmp/xfer.txt").read().splitlines()
for i,l in enumerate(lines):
    r=send(l,3)
    print(f"chunk {i+1}/{len(lines)} sent ({len(l)} bytes cmd)")
print(send("ls -la /tmp/x.b64",2))
print(send("gzip -dc /tmp/x.b64 > /tmp/xc.dtb && ls -la /tmp/xc.dtb",4))
p.close()
