#!/usr/bin/env python3
# Board RCW words from UEFI printout (as printed, 32-bit each)
W = [
 0x304B4B50,0x50005018,0x00000000,0x00000000,   # 0x00
 0x00000000,0x0000010C,0x00000000,0x00000000,   # 0x10
 0xA0012004,0x80250000,0x00000000,0x0006001B,   # 0x20
 0x02820400,0x00000000,0x00000000,0x00020000,   # 0x30
 0x00000000,0x00000000,0x00000000,0x00000000,   # 0x40
 0x00000000,0x00000000,0x00000000,0x00000000,   # 0x50
 0x00000000,0x00000000,0x85000000,0x00000000,   # 0x60
 0x10009608,0x22001F00,0x00000000,0x00000000,   # 0x70
]

def bswap(x):
    return int.from_bytes(x.to_bytes(4,'big'),'little')

def get_field(words, hi, lo, conv):
    # returns field value (hi=msb index, lo=lsb index, classic RCW numbering)
    val = 0
    for i in range(lo, hi+1):
        w = words[i//32]
        if conv in ('A','Aswap'):
            if conv=='Aswap': w=bswap(w)
            bit = (w >> (i % 32)) & 1
        else:  # 'B','Bswap' : MSB-first within word
            if conv=='Bswap': w=bswap(w)
            bit = (w >> (31 - (i % 32))) & 1
        val |= bit << (i - lo)
    return val

fields = {
 'SRDS_PRTCL_S1':(916,912),
 'SRDS_PRTCL_S2':(921,917),
 'SRDS_PRTCL_S3':(926,922),
 'SRDS_REFCLKF_DIS_S1':(927,927),
 'SRDS_PLL_REF_CLK_SEL_S1':(933,932),
 'SRDS_INTRA_REF_CLK_S1':(940,940),
 'SRDS_PLL_PD_PLL1':(896,896),
 'SRDS_PLL_PD_PLL2':(897,897),
 'SYSCLK_FREQ':(301,292),
 'BOOT_LOC':(264,260),
}
# Known board values (from UEFI): S1=22(0x16) S2=4 S3=2 SYSCLK=600
for conv in ('A','Aswap','B','Bswap'):
    print(f"--- convention {conv} ---")
    for k,(hi,lo) in fields.items():
        v = get_field(W,hi,lo,conv)
        extra = ''
        if k=='SYSCLK_FREQ': extra=f" (={v} MHz)"
        print(f"  {k:26s} = {v}  0x{v:x}{extra}")
    print()
