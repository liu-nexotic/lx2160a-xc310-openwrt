#!/usr/bin/env python3
# on-demand interactive command over /dev/ttyUSB4 (board serial console)
import sys, time, serial

port = serial.Serial('/dev/ttyUSB4', 115200, timeout=0.5)
cmd = sys.argv[1] if len(sys.argv) > 1 else ''
wait = float(sys.argv[2]) if len(sys.argv) > 2 else 1.5

def read_all():
    buf = b''
    while True:
        d = port.read(256)
        if not d:
            return buf
        buf += d

port.reset_input_buffer()
port.write(b'\r\n')
time.sleep(0.5)
read_all()
if cmd:
    port.write((cmd + '\n').encode())
    time.sleep(wait)
    out = read_all()
    sys.stdout.write(out.decode('utf-8', 'replace'))
port.close()
