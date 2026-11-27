import time,serial
p=serial.Serial("/dev/ttyUSB0",115200,timeout=0.2)
f=open("/tmp/cap4.log","ab")
e=time.time()+300
while time.time()<e:
    d=p.read(4096)
    if d: f.write(d); f.flush()
f.close()
