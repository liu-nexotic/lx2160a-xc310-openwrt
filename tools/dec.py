import struct
def rd(d,o): return struct.unpack(">I", d[o:o+4])[0]
def bit(d,n):
    w=rd(d,(n//32)*4); return (w>>(31-(n%32)))&1
def field(d,A,B,base_words):
    A+=base_words*32; B+=base_words*32
    width=A-B+1; v=0
    for i in range(width):
        v=(v<<1)|bit(d,B+i)
    return v
d=open("/mnt/c/Users/Administrator/Desktop/LX2160A/lx2160a d12.bin","rb").read(0x120)
FIELDS={"SYS_PLL_RAT":(6,2),"MEM_PLL_RAT":(15,10),"CGA_PLL1_RAT":(31,26),
  "BOOT_LOC":(264,260),"SYSCLK_FREQ":(301,292),
  "SRDS_PRTCL_S1":(916,912),"SRDS_PRTCL_S2":(921,917),"SRDS_PRTCL_S3":(926,922)}
for bw in (0,2):
  print(f"=== RCW base word={bw}")
  for n,(A,B) in FIELDS.items():
    val=field(d,A,B,bw); print(f"  {n:16s}={val:3d} (0x{val:x})")
print("words2..5:", [hex(rd(d,i*4)) for i in range(2,6)])
print("words28..31:", [hex(rd(d,i*4)) for i in range(28,32)])
