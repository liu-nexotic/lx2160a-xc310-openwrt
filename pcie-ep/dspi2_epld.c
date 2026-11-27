#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/mman.h>
#define BASE 0x2120000UL
static volatile uint32_t *R;
static void wr(unsigned o, uint32_t v){ R[o/4]=v; }
static uint32_t rd(unsigned o){ return R[o/4]; }
static int wait_tx(void){ for(int i=0;i<5000;i++){ uint32_t s=rd(0x2c); if(s&0x08080000) return -3; if(((s>>12)&0xf)<0x4) return 0; usleep(1);} return -1; }
static int wait_rx(void){ for(int i=0;i<5000;i++){ uint32_t s=rd(0x2c); if(s&0x08080000) return -3; if(s&0xf0) return 0; usleep(1);} return -2; }
static int xfer(const unsigned char*cmd,int cl,const unsigned char*d,int dl){
    for(int i=0;i<cl;i++){ if(wait_tx())return -1; uint32_t c=0x00010000u|cmd[i]; if(i+1<cl||dl>0)c|=0x80000000u; wr(0x34,c); if(wait_rx())return -2; rd(0x38);}
    for(int i=0;i<dl;i++){ if(wait_tx())return -1; uint32_t c=0x00010000u|d[i]; if(i+1<dl)c|=0x80000000u; wr(0x34,c); if(wait_rx())return -2; rd(0x38);}
    return 0;
}
int main(int argc,char**argv){
    int fd=open("/dev/mem",O_RDWR|O_SYNC);
    if(fd<0){perror("open");return 1;}
    void*p=mmap(NULL,0x1000,PROT_READ|PROT_WRITE,MAP_SHARED,fd,BASE);
    if(p==MAP_FAILED){perror("mmap");return 1;}
    R=(volatile uint32_t*)p;
    if(argc<2){printf("usage: %s dump|ack|w <addr> <val> <trail>\n",argv[0]);return 1;}
    if(!strcmp(argv[1],"dump")){
        printf("MCR=%08x CTAR0=%08x SR=%08x\n",rd(0),rd(0x0c),rd(0x2c)); return 0;
    }
    wr(0, 0x80ff0000u|0xc00|1); wr(0x30,0); wr(0x0c,0x3e000014); wr(0x2c,0x9a0a0000u); wr(0,0x80ff0000u|0xc00);
    if(!strcmp(argv[1],"ack")){
        unsigned char cmd[3]={0x20,0x00,0x66}, dat[3]={0x00,0x01,0x66};
        printf("ack rc=%d\n",xfer(cmd,3,dat,3));
    } else if(!strcmp(argv[1],"w") && argc>=5){
        unsigned a=strtoul(argv[2],0,0), v=strtoul(argv[3],0,0), t=strtoul(argv[4],0,0);
        unsigned char cmd[3]={0x20|((a>>16)&0xff),(a>>8)&0xff,a&0xff};
        unsigned char dat[3]={(v>>8)&0xff,v&0xff,t&0xff};
        printf("write 0x%04x=0x%04x trail=0x%02x rc=%d\n",a,v,t,xfer(cmd,3,dat,3));
    } else { printf("bad args\n"); return 1; }
    wr(0,0x80ff0000u|0xc00|1);
    return 0;
}
