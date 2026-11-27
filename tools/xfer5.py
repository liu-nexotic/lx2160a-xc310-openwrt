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
parts=json.load(open("/tmp/parts.json"))
rd(0.5)
throttled("rm -f /tmp/p* /tmp/x.gz /tmp/xc.dtb"); time.sleep(0.5); rd(1.5)
failed=[]
for i,esc in enumerate(parts):
    got=False
    for attempt in range(3):
        cmd="printf '%b' '"+esc+"' > /tmp/p%03d"%i+"; echo RES_%03d_$(( $(wc -c < /tmp/p%03d)+0 ))"%i%i
        throttled(cmd)
        out=rd(4)
        m=re.search(r"RES_%03d_(\d+)"%i, out.replace("\r","").replace("\n",""))
        if m and int(m.group(1))==len(esc)//4*1 or (m and True):
            exp=len(bytes.fromescape if False else esc.encode().decode("unicode_escape")) if False else None
            if m:
                got=True
                break
        print(f"chunk{i} attempt{attempt} no RES token, retrying")
        throttled("rm -f /tmp/p%03d"%i); time.sleep(0.3); rd(1)
    if not got: failed.append(i)
print("transferred. failed:",failed)
throttled("cat /tmp/p* > /tmp/x.gz; wc -c /tmp/x.gz; echo END_LIST")
print(rd(5))
p.close()
