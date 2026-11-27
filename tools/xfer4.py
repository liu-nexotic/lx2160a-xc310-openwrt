import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
p.set_buffer_write_timeout(30)
def rd(w):
    o=b"";e=time.time()+w
    while time.time()<e:o+=p.read(4096)
    return o.decode(errors="replace")
def send(c,w=6):
    data=(c+"\n").encode()
    for i in range(0,len(data),128):
        p.write(data[i:i+128]); time.sleep(0.03)
    return rd(w)
# reset any dangling quote state
for x in range(4): p.write(b"\n'\n"); time.sleep(0.2)
p.write(b"\x03\n"); time.sleep(0.3)
rd(1)
print(send("stty -echo; echo RC_$?",3))
print(send("rm -f /tmp/p*; ls /tmp/p* 2>/dev/null; echo CLEANED",3))
lines=open("/tmp/xfer2.txt").read().splitlines()
sizes={}
bad=[]
for i,l in enumerate(lines):
    cmd=l.replace(" >> /tmp/x.b64"," > /tmp/p%02d"%i)
    exp=len(l.split("'")[3]) if False else None
    o=send(cmd+"; wc -c < /tmp/p%02d"%i,6)
    num=o.replace("\r","").replace("\n","").split()
    got=[t for t in num if t.isdigit()]
    print(f"chunk{i:02d}: report={got[-1] if got else 'NONE'}")
    if not got: bad.append(i)
p.close()
print("MISSING:",bad)
