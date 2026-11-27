import time,serial,json,re
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def throttled(c):
    d=(c+"\n").encode()
    for i in range(0,len(d),64):
        p.write(d[i:i+64]); time.sleep(0.02)
J=json.load(open("/tmp/parts.json")); parts=J["parts"]; exp=J["exp"]
rd(0.5)
throttled("rm -f /tmp/p* /tmp/x.gz /tmp/xc.dtb"); time.sleep(0.5); rd(1.5)
bad=[]
for i,esc in enumerate(parts):
    ok=False
    for att in range(3):
        cmd="printf '%b' '"+esc+"' > /tmp/p%03d"%i+"; echo RES%03d_$(wc -c < /tmp/p%03d)"%(i,i)
        throttled(cmd)
        out=rd(4).replace("\r","").replace("\n","")
        m=re.search(r"RES%03d_(\d+)"%i,out)
        if m and int(m.group(1))==exp[i]:
            ok=True; break
        throttled("rm -f /tmp/p%03d"%i); time.sleep(0.3); rd(1)
    if not ok: bad.append(i)
print("BAD chunks:",bad)
throttled("cat /tmp/p* > /tmp/x.gz; wc -c /tmp/x.gz")
out=rd(5).replace("\r","")
m=re.findall(r"(\d+) /tmp/x.gz",out)
print("x.gz size:",m)
throttled("gzip -dc /tmp/x.gz > /tmp/xc.dtb && echo UNZIP_OK_77 && ls -la /tmp/xc.dtb")
print(rd(4))
p.close()
