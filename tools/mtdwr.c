#include <stdio.h>
#include <stdlib.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <mtd/mtd-user.h>
#include <string.h>
int main(int argc,char**argv){
  if(argc<4){fprintf(stderr,"use: mtdwr DEV OFFSET FILE\n");return 1;}
  long off=strtol(argv[2],0,0);
  FILE *f=fopen(argv[3],"rb"); if(!f){perror("open file");return 1;}
  fseek(f,0,SEEK_END); long len=ftell(f); fseek(f,0,SEEK_SET);
  char *buf=malloc(len); fread(buf,1,len,f);
  int fd=open(argv[1],O_RDWR); if(fd<0){perror("open mtd");return 1;}
  struct mtd_info_info;
  mtd_info_t mi; if(ioctl(fd, MEMGETINFO, &mi)){perror("getinfo");return 1;}
  erase_info_t ei; ei.start=off & ~(mi.erasesize-1); ei.length=mi.erasesize;
  printf("erase @0x%llx (size %d)\n", ei.start, ei.length);
  if(ioctl(fd, MEMERASE, &ei)){perror("erase");return 1;}
  if(lseek(fd, off, SEEK_SET)<0){perror("seek");return 1;}
  long w=0; while(w<len){ long n=write(fd, buf+w, len-w); if(n<=0){perror("write");return 1;} w+=n; }
  printf("wrote %ld bytes @0x%lx\n", w, off);
  lseek(fd, off, SEEK_SET);
  char *rb=malloc(len); if(read(fd, rb, len)!=len){printf("short verify read\n");return 1;}
  if(memcmp(rb,buf,len)){ printf("VERIFY FAILED\n"); return 2; }
  printf("VERIFY OK\n");
  return 0;
}

