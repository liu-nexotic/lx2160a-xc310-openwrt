import sys, time, serial
port = serial.Serial("/dev/ttyUSB0", 115200, timeout=0.3)
cmd = sys.argv[1] if len(sys.argv) > 1 else ""
wait = float(sys.argv[2]) if len(sys.argv) > 2 else 3
if cmd:
    port.write((cmd + "\n").encode())
    time.sleep(0.2)
end = time.time() + wait
out = b""
while time.time() < end:
    out += port.read(4096)
port.close()
print(out.decode(errors="replace"))
