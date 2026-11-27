import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def drain(w):
    e=time.time()+w;o=b""
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def send(c,w=6.0):
    p.write((c+"\n").encode()); time.sleep(0.15)
    return drain(w)
send("rm -f /tmp/p*; echo CLEAN",2)
lines=open("/tmp/xfer2.txt").read().splitlines()
ok=True
for i,l in enumerate(lines):
    cmd=l.replace(" >> /tmp/x.b64"," > /tmp/p%02d"%i)
    marker="M%02dOK"%i
    out=send(cmd+"; echo "+marker,6)
    if marker not in out:
        print(f"chunk {i} MISSING marker, retry once")
        out=send("rm -f /tmp/p%02d"%i+";"+cmd+"; echo "+marker,8)
        if marker not in out:
            print(f"chunk {i} FAILED"); ok=False; break
print("transfer", "OK" if ok else "FAIL")
out=send("cat /tmp/p* > /tmp/x.gz; wc -c /tmp/x.gz",4); print(out)
out=send("gzip -dc /tmp/x.gz > /tmp/xc.dtb; ls -la /tmp/xc.dtb",4); print(out)
p.close()
