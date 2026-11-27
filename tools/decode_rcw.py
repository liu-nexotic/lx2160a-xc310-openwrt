import re
tools=r"C:\Users\Administrator\Desktop\LX2160A\tools"
rcwi=open(tools+r"\lx2160a.rcwi").read()
# parse field defs like NAME[hi:lo] or NAME[bit]
fields=[]
for m in re.finditer(r'^([A-Z0-9_]+)\[(\d+)(?::(\d+))?\]\s*$', rcwi, re.M):
    n,a,b=m.group(1),int(m.group(2)),m.group(3)
    hi,lo=(int(b),a) if b else (a,a)
    fields.append((n,hi,lo))
data=open(tools+r"\..\lx2160a d12.bin","rb").read()
rcw=data[0x00:0x400]
import struct
words=[struct.unpack(">I",rcw[i:i+4])[0] for i in range(0,0x400,4)]
def get(field, msb_first, base_word):
    n,hi,lo=field
    width=hi-lo+1
    # absolute bit index from base (base_word-th word start)
    if msb_first:
        start=hi  # counted from MSB of base word
    else:
        start=lo
    widx=base_word+start//32; b=start%32
    # extract width bits, taking LSB at 'b' going downward for classic(MSB-numbering) too:
    # in both conventions field [hi:lo] means: value = word >> lo & mask if LSB0.
    if not msb_first:
        w=words[widx]
        return (w>>lo)&((1<<width)-1) if widx< len(words) else None
    else:
        # classic: bit0 = MSB of word0 of region -> field[hi:lo]: shift = 31-hi within its word
        w=words[base_word+ (hi//32)]
        shift=31-(hi%32)
        if shift-width+1 <0: return None
        return (w>>shift-width+1)&((1<<width)-1)
targets=["SYS_PLL_RAT","MEM_PLL_RAT","MEM2_PLL_RAT","CGA_PLL1_RAT","CGA_PLL2_RAT","CGB_PLL1_RAT","CGB_PLL2_RAT","BOOT_LOC","SRDS_PRTCL_S1","SRDS_PRTCL_S2","SRDS_PRTCL_S3","SRDS_DIV_PEX_S1","SRDS_DIV_PEX_S2","SRDS_DIV_PEX_S3","SYSCLK_FREQ","HWA_CGA_M1_CLK_SEL","HWA_CGB_M1_CLK_SEL","IIC2_PMUX","USB3_CLK_FSEL","SRDS_PLL_PD_PLL5","SRDS_PLL_REF_CLK_SEL_S1"]
sel=[f for f in fields if f[0] in targets]
for base in (0,2):
    for msb in (False,True):
        print(f"--- base_word={base} classic_msb={msb}")
        out={}
        for f in sel:
            v=get(f,msb,base)
            out[f[0]]=v
        print(out)
