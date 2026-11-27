#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/mman.h>
#define BASE 0x3800000UL
static volatile uint8_t *C;
static uint16_t u16(unsigned o){ return *(volatile uint16_t*)(C+o); }
static uint32_t u32(unsigned o){ return *(volatile uint32_t*)(C+o); }
int main(int argc,char**argv){
    int fd=open("/dev/mem",O_RDWR|O_SYNC);
    if(fd<0){perror("open /dev/mem");return 1;}
    void*p=mmap(NULL,0x10000,PROT_READ|PROT_WRITE,MAP_SHARED,fd,BASE);
    if(p==MAP_FAILED){perror("mmap");return 1;}
    C=(volatile uint8_t*)p;
    const char*m=argc>1?argv[1]:"dump";
    if(!strcmp(m,"dump")){
        printf("VID:DID=%04x:%04x class=%06x hdr=%02x\n",u16(0),u16(2),u32(8)>>8,C[0x0e]);
        printf("BAR0=%08x BAR1=%08x BAR2=%08x/%08x BAR4=%08x/%08x\n",
               u32(0x10),u32(0x14),u32(0x18),u32(0x1c),u32(0x20),u32(0x24));
        printf("cmd=%04x\n",u16(4));
        unsigned off=0x100; int n=0;
        while(off && off<0x1000 && n++<20){
            uint32_t h=u32(off); unsigned id=h&0xffff, nxt=(h>>20)&0xffc;
            printf("  extcap off=0x%03x id=0x%04x next=0x%03x\n",off,id,nxt);
            if(id==0x0010) printf("    SRIOV numvf=%04x VFBAR0=%08x VFBAR2=%08x\n",u16(off+0x0e),u32(off+0x24),u32(off+0x2c));
            if(nxt==0||nxt==off) break;
            off=nxt;
        }
        printf("MISC=%08x\n",u32(0x8bc));
    } else if(!strcmp(m,"fix")){
        unsigned prev=0, off=0x100, n=0, target=0;
        while(off && off<0x1000 && n++<24){
            uint32_t h=u32(off); unsigned id=h&0xffff, nxt=(h>>20)&0xffc;
            if(id==0x0010){target=off;break;}
            prev=off;
            if(nxt==0||nxt==off) break;
            off=nxt;
        }
        *(volatile uint32_t*)(C+0x8bc)=u32(0x8bc)|1;
        if(target){
            uint32_t h=u32(target); unsigned nxt=(h>>20)&0xffc;
            *(volatile uint32_t*)(C+prev)=(u32(prev)&0xfffff)|((nxt&0xffc)<<20);
            printf("hid SRIOV@0x%03x\n",target);
        } else printf("SRIOV already hidden\n");
        *(volatile uint16_t*)(C+0x8000)=0xffff;
        *(volatile uint16_t*)(C+0x8002)=0xffff;
        *(volatile uint32_t*)(C+0x8bc)=0;
        printf("PF1=%04x:%04x\n",u16(0x8000),u16(0x8002));
    } else if(!strcmp(m,"pref")){
        *(volatile uint32_t*)(C+0x8bc)=u32(0x8bc)|1;
        *(volatile uint32_t*)(C+0x18)=0x0c; *(volatile uint32_t*)(C+0x1c)=0;
        *(volatile uint32_t*)(C+0x20)=0x0c; *(volatile uint32_t*)(C+0x24)=0;
        *(volatile uint32_t*)(C+0x8bc)=0;
        printf("BAR2=%08x BAR4=%08x\n",u32(0x18),u32(0x20));
    } else if(!strcmp(m,"cls") && argc>2){
        unsigned long v=strtoul(argv[2],0,0);
        *(volatile uint32_t*)(C+0x8bc)=u32(0x8bc)|1;
        C[0x09]=(v>>16)&0xff; C[0x0a]=(v>>8)&0xff; C[0x0b]=v&0xff;
        *(volatile uint32_t*)(C+0x8bc)=0;
        printf("class=%06x (read %06x)\n",(unsigned)v,u32(8)>>8);
    } else if(!strcmp(m,"addr") && argc>3){
        unsigned long b0=strtoul(argv[2],0,0), b4=strtoul(argv[3],0,0);
        *(volatile uint32_t*)(C+0x8bc)=u32(0x8bc)|1;
        *(volatile uint32_t*)(C+0x10)=(uint32_t)(b0|0x4);          /* BAR0 32bit mem */
        *(volatile uint32_t*)(C+0x18)=(uint32_t)(b4|0x0c);         /* BAR2 64bit pref */
        *(volatile uint32_t*)(C+0x1c)=(uint32_t)(b4>>32);
        *(volatile uint32_t*)(C+0x20)=(uint32_t)((b4+0x100000)|0x0c); /* BAR4 */
        *(volatile uint32_t*)(C+0x24)=(uint32_t)((b4+0x100000)>>32);
        *(volatile uint32_t*)(C+0x8bc)=0;
        printf("BAR0=%08x BAR2=%08x/%08x BAR4=%08x/%08x\n",u32(0x10),u32(0x18),u32(0x1c),u32(0x20),u32(0x24));
    } else if(!strcmp(m,"atu")){
        int i;
        for(i=0;i<8;i++){
            unsigned long base=0x2100000000UL + (unsigned long)i*0x200;
            *(volatile uint32_t*)(C+0x900)=0x80000000u|(unsigned)i; for(volatile int d=0;d<2000;d++); (void)u32(0x900);
            printf("in %d: c1=%08x c2=%08x base=%08x%08x lim=%08x%08x tgt=%08x%08x\n",
                   i,u32(0x904),u32(0x908),u32(0x910),u32(0x90c),u32(0x918),u32(0x914),u32(0x920),u32(0x91c));
        }
        for(i=0;i<4;i++){
            *(volatile uint32_t*)(C+0x900)=(unsigned)i; for(volatile int d=0;d<2000;d++); (void)u32(0x900);
            printf("out %d: c1=%08x c2=%08x base=%08x%08x lim=%08x%08x tgt=%08x%08x\n",
                   i,u32(0x904),u32(0x908),u32(0x910),u32(0x90c),u32(0x918),u32(0x914),u32(0x920),u32(0x91c));
        }
        *(volatile uint32_t*)(C+0x900)=0;
    } else if(!strcmp(m,"atuin") && argc>5){
        unsigned long pci_a=strtoul(argv[2],0,0), loc_a=strtoul(argv[3],0,0), sz=strtoul(argv[4],0,0);
        int idx=atoi(argv[5]);
        *(volatile uint32_t*)(C+0x900)=0x80000000u|(unsigned)idx;
        for(volatile int d=0;d<2000;d++); (void)u32(0x900);
        *(volatile uint32_t*)(C+0x904)=0;                       /* CTRL1: mem */
        *(volatile uint32_t*)(C+0x90c)=(uint32_t)pci_a;         /* lower base */
        *(volatile uint32_t*)(C+0x910)=(uint32_t)(pci_a>>32);   /* upper base */
        *(volatile uint32_t*)(C+0x914)=(uint32_t)(pci_a+sz-1);  /* limit */
        *(volatile uint32_t*)(C+0x918)=(uint32_t)(loc_a);       /* lower target */
        *(volatile uint32_t*)(C+0x91c)=(uint32_t)(loc_a>>32);   /* upper target */
        *(volatile uint32_t*)(C+0x908)=0x80000000u;             /* CTRL2: enable */
        printf("ATU-in %d: PCI %08lx -> LOCAL %08lx size %lx\n",idx,pci_a,loc_a,sz);
        printf("  c2=%08x base=%08x%08x lim=%08x tgt=%08x%08x\n",
               u32(0x908),u32(0x910),u32(0x90c),u32(0x914),u32(0x91c),u32(0x918));
        *(volatile uint32_t*)(C+0x900)=0;
    } else if(!strcmp(m,"bar4") && argc>2){
        unsigned long a=strtoul(argv[2],0,0);
        *(volatile uint32_t*)(C+0x8bc)=u32(0x8bc)|1;
        *(volatile uint32_t*)(C+0x20)=(uint32_t)(a|0x4);
        *(volatile uint32_t*)(C+0x24)=0;
        *(volatile uint16_t*)(C+0x04)=0x0006;
        *(volatile uint32_t*)(C+0x8bc)=0;
        printf("BAR4=%08x CMD=%04x\n",u32(0x20),u16(4));
    } else if(!strcmp(m,"find") && argc>4){
        unsigned long a=strtoul(argv[2],0,0); unsigned long len=strtoul(argv[3],0,0);
        unsigned long val=strtoul(argv[4],0,0);
        int f2=open("/dev/mem",O_RDWR|O_SYNC);
        unsigned long pg=a&~(0xfffUL);
        if(len>0x100000) len=0x100000;
        void*q=mmap(NULL,len+(a-pg),PROT_READ|PROT_WRITE,MAP_SHARED,f2,pg);
        if(q==MAP_FAILED){perror("mmap find");return 1;}
        uint32_t *b=(uint32_t*)((unsigned char*)q+(a-pg));
        unsigned long n=len/4; int found=0;
        for(unsigned long i=0;i<n;i++) if(b[i]==(uint32_t)val){ printf("  offset 0x%lx (abs 0x%lx)\n", i*4, a+i*4); found++; if(found>20) break; }
        if(!found) printf("  (not found in 0x%lx+0x%lx)\n",a,len);
        munmap(q,len+(a-pg));
    } else if(!strcmp(m,"bar") && argc>2){
        *(volatile uint32_t*)(C+0x8bc)=u32(0x8bc)|1;
        *(volatile uint32_t*)(C+0x10)=strtoul(argv[2],0,0);
        *(volatile uint16_t*)(C+0x04)=0x0006;
        *(volatile uint32_t*)(C+0x8bc)=0;
        printf("BAR0=%08x CMD=%04x\n",u32(0x10),u16(4));
    } else if(!strcmp(m,"memw") && argc>3){
        unsigned long a=strtoul(argv[2],0,0);
        int f2=open("/dev/mem",O_RDWR|O_SYNC);
        unsigned long pg=a&~(0xfffUL);
        void*q=mmap(NULL,0x1000,PROT_READ|PROT_WRITE,MAP_SHARED,f2,pg);
        if(q==MAP_FAILED){perror("mmap memw");return 1;}
        unsigned char*b=(unsigned char*)q+(a-pg);
        const char*h=argv[3]; int n=strlen(h)/2;
        for(int i=0;i<n;i++){ unsigned v; sscanf(h+2*i,"%2x",&v); b[i]=(unsigned char)v; }
        printf("wrote %d bytes at %08lx\n",n,a);
    } else if(!strcmp(m,"mem") && argc>3){
        unsigned long a=strtoul(argv[2],0,0), len=strtoul(argv[3],0,0);
        int f2=open("/dev/mem",O_RDWR|O_SYNC);
        unsigned long pg=a&~(0xfffUL);
        void*q=mmap(NULL,len+(a-pg),PROT_READ|PROT_WRITE,MAP_SHARED,f2,pg);
        if(q==MAP_FAILED){perror("mmap mem");return 1;}
        unsigned char*b=(unsigned char*)q+(a-pg);
        printf("phys %08lx:",a);
        for(unsigned long i=0;i<len;i++) printf(" %02x",b[i]);
        printf("\n");
    } else printf("usage: dump|fix|pref|bar <a>|mem <a> <n>\n");
    return 0;
}
